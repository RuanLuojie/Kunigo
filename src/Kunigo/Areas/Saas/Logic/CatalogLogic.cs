using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using Models.Access;
using Npgsql;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>目錄管理：管理員排左邊的功能選單：有哪些目錄、畫面，叫什麼、用什麼圖示、照什麼順序、顯不顯示</summary>
/// <remarks>目錄是模組（最上層）和群組，畫面是頁，按鈕是頁底下的 component（每個畫面真的有的，這裡只列出來）；改了一格就存，每個人的功能選單下一個請求就照新的。</remarks>
public partial class CatalogLogic(CatalogStore store, AuditStore audit)
{
    private const string PageKey = "catalog";

    // 這一頁自己的網址，和碰到它時回的話
    private const string SelfUrl = "Catalog/Index";
    private const string SelfText = "目錄管理要一直進得來，它和它的上一層不能隱藏、移除、搬到別的目錄，它的網址也不能改";

    #region 目錄管理

    /// <summary>目錄樹：每個目錄、畫面一列，照功能選單的順序（按鈕不列）；整份有幾個目錄、幾個畫面</summary>
    public Tree Open()
    {
        // 整份目錄
        var rows = store.QueryGrantItems();

        return new Tree
        {
            rows = [.. rows.Where(row => row.asset_type is "module" or "group" or "page")],
            folders = rows.Select(row => row.folder_total.GetValueOrDefault()).FirstOrDefault(),
            pages = rows.Select(row => row.page_total.GetValueOrDefault()).FirstOrDefault(),
        };
    }

    /// <summary>選到的那一項的設定；沒給、不在了就是第一個畫面，一個畫面都沒有是第一個目錄</summary>
    /// <param name="id">那一項的編號</param>
    public Item Look(int? id)
    {
        // 整份目錄；選到的那一項
        var rows = store.QueryGrantItems();
        var item = rows.Where(row => row.asset_type != "component").FirstOrDefault(row => row.asset_id == id)
            ?? rows.FirstOrDefault(row => row.asset_type == "page")
            ?? rows.FirstOrDefault(row => row.asset_type != "component");

        // 它的上一層、那個畫面的按鈕（排在它後面的那幾列）；畫面能放進的每一個目錄（群組前面帶它的模組）
        var parent = rows.FirstOrDefault(row => item?.parent_code != null && row.code == item.parent_code);
        var parts = rows.SkipWhile(row => row.asset_id != item?.asset_id).Skip(1).TakeWhile(row => row.asset_type == "component").ToList();
        var folders = rows.Where(row => row.asset_type is "module" or "group").Select(row => new Option
        {
            value = string.Concat(row.code),
            label = string.Join(" › ", rows.Where(top => row.asset_type == "group" && top.code == row.parent_code).Select(top => top.title).Append(row.title)),
        }).ToList();

        return new Item { items = [.. new[] { item }.OfType<vw_grant>()], parent = parent, parts = parts, folders = folders };
    }

    /// <summary>改了一格就存：名稱、圖示、顯示；畫面另外有目錄、網址、權限 ID；有任何一個寫不成就不寫，回原因</summary>
    /// <param name="input">那一項和它現在的每一格（沒送上來的維持原值）</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Save(SaveInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 現在的樣子、整份目錄、那個畫面的按鈕
        var held = store.QueryGrantItem(input.id);
        var rows = store.QueryGrantItems();
        var page = held?.asset_type == "page";
        var parts = rows.SkipWhile(row => row.asset_id != held?.asset_id).Skip(1).TakeWhile(row => row.asset_type == "component").ToList();

        // 存好之後的樣子：目錄、網址、權限 ID 只有畫面改得到
        var title = (input.title ?? held?.title ?? "").Trim();
        var icon = (input.icon ?? held?.icon ?? "").Trim();
        var url = new[] { (input.url ?? held?.url ?? "").Trim() }.Where(_ => page).DefaultIfEmpty(string.Concat(held?.url)).First();
        var code = new[] { (input.code ?? held?.code ?? "").Trim() }.Where(_ => page).DefaultIfEmpty(string.Concat(held?.code)).First();
        var parentCode = new[] { (input.parent ?? held?.parent_code ?? "").Trim() }.Where(_ => page).DefaultIfEmpty(string.Concat(held?.parent_code)).First();
        var shown = input.shown ?? held?.is_active ?? false;
        var target = rows.FirstOrDefault(row => row.asset_type is "module" or "group" && row.code == parentCode);
        var moved = page && parentCode != held?.parent_code;
        var longest = parts.Select(row => string.Concat(row.url).Length - string.Concat(held?.url).Length).DefaultIfEmpty(0).Max();

        // 寫不成的原因
        var reasons = new[]
        {
            (when: held == null || held.asset_type is not ("module" or "group" or "page"), text: "這一項已經不存在，重新整理後再看"),
            (when: title.Length is 0 or > 100, text: "名稱要 1–100 個字"),
            (when: icon != "" && !IconRule().IsMatch(icon), text: "圖示要是 Lucide 的英文名稱"),
            (when: page && target == null, text: "要選目錄"),
            (when: page && url != "" && !UrlRule().IsMatch(url), text: "網址要寫成「控制器/動作」，例：Mail/Index"),
            (when: page && code != "" && !CodeRule().IsMatch(code), text: "權限 ID 只能用小寫英文、數字和 -，最多 50 個字"),
            (when: page && code != "" && code.Length + longest > 50, text: "權限 ID 加上按鈕的代號超過 50 個字，權限 ID 短一點"),
            (when: page && shown && (url == "" || code == ""), text: "填好網址和權限 ID 才能顯示"),
            (when: Guards(rows, held) && (!shown || moved || url != string.Concat(held!.url)), text: SelfText),
        }.Where(one => one.when).Select(one => one.text).Distinct().ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 寫：這一項整列換成新的樣子；換了目錄的排到新目錄最後；模組的短名跟著名稱
        var last = rows.Where(row => row.parent_code == parentCode && row.asset_type != "component").Select(row => row.sort_order.GetValueOrDefault()).DefaultIfEmpty(0).Max();
        var row = Row(held!);
        row.title = title;
        row.icon = new[] { icon }.Where(one => one != "").FirstOrDefault();
        row.url = new[] { url }.Where(one => one != "").FirstOrDefault();
        row.code = new[] { code }.Where(one => one != "").FirstOrDefault();
        row.parent_code = new[] { parentCode }.Where(one => one != "").FirstOrDefault();
        row.sort_order = moved ? last + 1 : held!.sort_order;
        row.short_title = new[] { Short(title) }.Where(_ => held!.asset_type == "module").FirstOrDefault();
        row.is_active = shown;

        try
        {
            store.InsertAssetRegistryList([row]);
        }
        catch (DbUpdateException error) when (error.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation })
        {
            return PageData.Answer.Error($"權限 ID「{code}」已經有別的項目用了");
        }

        // 授權跟著走：原本拿到舊代碼的組織、角色、人員改拿新的（權限 ID 清空的是拿掉），不能按的按鈕也跟著換
        new[] { held!.code }.OfType<string>().Where(one => page && one != row.code).ToList().ForEach(one => store.ReplaceAssetCodes([one], [row.code]));

        // 記一筆紀錄：改了哪些欄位
        var folderName = (string? one) => string.Concat(rows.FirstOrDefault(row => row.code == one)?.title);
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, row.id.ToString(), title, "update",
        [
            new PageData.Change { name = "名稱", from = string.Concat(held.title), to = title },
            new PageData.Change { name = "圖示", from = string.Concat(held.icon), to = string.Concat(row.icon) },
            new PageData.Change { name = "目錄", from = folderName(held.parent_code), to = folderName(row.parent_code) },
            new PageData.Change { name = "網址", from = string.Concat(held.url), to = string.Concat(row.url) },
            new PageData.Change { name = "權限 ID", from = string.Concat(held.code), to = string.Concat(row.code) },
            new PageData.Change { name = "顯示", from = Shown(held.is_active), to = Shown(row.is_active) },
        ])], cancellationToken);

        return PageData.Answer.Success($"存好了「{title}」", row.id.ToString(), title);
    }

    /// <summary>對目錄樹做一件事：新增目錄（add-folder）、新增畫面（add-page）、上移（up）、下移（down）、拖曳放下（drop）、移除（remove）</summary>
    /// <param name="input">哪一項、做什麼；拖曳帶放到哪一項，新增帶名稱，移除帶打出來的名稱</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> Act(ActInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 整份目錄；那一項、放到的那一項
        var rows = store.QueryGrantItems();
        var held = rows.FirstOrDefault(row => row.asset_id == input.id);
        var target = rows.FirstOrDefault(row => row.asset_id == input.target);
        var name = string.Concat(input.name).Trim();
        var folder = held?.asset_type is "module" or "group";

        // 拖曳：放到哪一個目錄底下、排在哪一個前面（空的是排到最後）
        var drop = (held?.asset_type, target?.asset_type) switch
        {
            ("page", "page") => (ok: held!.asset_id != target!.asset_id, parent: target.parent_code, before: target.asset_id),
            ("page", "module" or "group") => (ok: true, parent: target!.code, before: (int?)null),
            ("module", "module") or ("group", "group") => (ok: held!.asset_id != target!.asset_id, parent: target.parent_code, before: target.asset_id),
            _ => (ok: false, parent: (string?)null, before: (int?)null),
        };

        // 做不成的原因
        var reasons = new[]
        {
            (when: input.action is not ("add-folder" or "add-page" or "up" or "down" or "drop" or "remove"), text: "沒有這個動作"),
            (when: input.action != "add-folder" && (held == null || held.asset_type == "component"), text: "這一項已經不存在，重新整理後再看"),
            (when: input.action is "add-folder" or "add-page" && name.Length is 0 or > 100, text: "名稱要 1–100 個字"),
            (when: input.action == "add-page" && held != null && !folder, text: "畫面要加在目錄裡"),
            (when: input.action == "drop" && !drop.ok, text: "畫面放到畫面或目錄上，目錄放到同一層的目錄上"),
            (when: input.action == "remove" && held != null && name != held.title, text: "打出的名稱不對"),
            (when: Guards(rows, held) && (input.action == "remove" || (input.action == "drop" && drop.ok && drop.parent != held!.parent_code)), text: SelfText),
        }.Where(one => one.when).Select(one => one.text).Distinct().ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 同一層的每一項（照現在的順序）；排好之後每一項寫回自己的順序
        var siblings = (string? parent) => rows.Where(row => row.parent_code == parent && row.asset_type != "component").ToList();
        var order = (List<vw_grant> list) => list.Select((one, seat) => { var row = Row(one); row.sort_order = seat + 1; return row; }).ToList();
        var done = new Dictionary<string, Func<PageData.Answer>>
        {
            // 新增目錄：排到最下面，顯示中；代碼由站台給
            ["add-folder"] = () =>
            {
                var row = new asset_registry { type = "module", code = $"folder-{Guid.NewGuid():N}"[..15], title = name, icon = "folder", short_title = Short(name),
                    sort_order = siblings(null).Select(one => one.sort_order.GetValueOrDefault()).DefaultIfEmpty(0).Max() + 1, is_active = true };
                store.InsertAssetRegistryList([row]);
                return PageData.Answer.Success($"加了目錄「{name}」", row.id.ToString(), name);
            },
            // 新增畫面：排到那個目錄最後，隱藏中，網址和權限 ID 等管理員填
            ["add-page"] = () =>
            {
                var row = new asset_registry { type = "page", title = name, icon = "file-text", parent_code = held!.code,
                    sort_order = siblings(held.code).Select(one => one.sort_order.GetValueOrDefault()).DefaultIfEmpty(0).Max() + 1, is_active = false };
                store.InsertAssetRegistryList([row]);
                return PageData.Answer.Success($"加了畫面「{name}」到「{held.title}」，填好網址和權限 ID 再打開「顯示」", row.id.ToString(), name);
            },
            // 上移、下移：在同一層裡跟前一個、後一個換位置
            ["up"] = () => Shift(-1),
            ["down"] = () => Shift(1),
            // 拖曳：從原本那一層拿掉，放進新的那一層（排在放到的那一項前面，或最後）
            ["drop"] = () =>
            {
                var list = siblings(drop.parent).Where(one => one.asset_id != held!.asset_id).ToList();
                var at = new[] { list.FindIndex(one => one.asset_id == drop.before) }.Where(seat => seat >= 0).DefaultIfEmpty(list.Count).First();
                list.Insert(at, held!);
                var rowsNow = order(list);
                rowsNow.Where(one => one.id == held!.asset_id).ToList().ForEach(one => one.parent_code = drop.parent);
                store.InsertAssetRegistryList(rowsNow);
                return PageData.Answer.Success($"搬好了「{held!.title}」", held.asset_id.ToString(), held.title);
            },
            // 移除：它和它底下每一層一起刪；授權（連同不能按的按鈕）從每一個組織、角色、人員拿掉；登記的按鈕照網址認畫面，留著
            ["remove"] = () =>
            {
                var gone = rows.SkipWhile(one => one.asset_id != held!.asset_id).Take(1)
                    .Concat(rows.SkipWhile(one => one.asset_id != held!.asset_id).Skip(1).TakeWhile(one => one.depth > held!.depth)).ToList();
                var own = gone.Where(one => one.asset_type != "component").ToList();
                store.DeleteAssetRegistryList([.. own.Select(one => one.asset_id.GetValueOrDefault())]);
                var codes = own.Select(one => one.code).OfType<string>().ToList();
                new[] { codes }.Where(list => list.Count > 0).ToList().ForEach(list => store.ReplaceAssetCodes(list, [.. list.Select(_ => (string?)null)]));
                return PageData.Answer.Success($"已移除「{held!.title}」", null, held.title);
            },
        };

        // 上移、下移：換到第幾個
        PageData.Answer Shift(int step)
        {
            var list = siblings(held!.parent_code);
            var from = list.FindIndex(one => one.asset_id == held.asset_id);
            var to = Math.Clamp(from + step, 0, list.Count - 1);
            list.RemoveAt(from);
            list.Insert(to, held);
            store.InsertAssetRegistryList(order(list));
            return PageData.Answer.Success($"「{held.title}」排到第 {to + 1} 個", held.asset_id.ToString(), held.title);
        }

        var answer = done[input.action]();

        // 記一筆紀錄
        var action = new Dictionary<string, string> { ["add-folder"] = "create", ["add-page"] = "create", ["remove"] = "delete" }.GetValueOrDefault(input.action, "update");
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, string.Concat(answer.id ?? held?.asset_id.ToString()), string.Concat(answer.name), action, [])], cancellationToken);

        return answer;
    }

    #endregion

    #region 機械動作

    /// <summary>目錄裡的一項寫回 asset_registry 時的整列（從 vw_grant 的 catalog 那一列帶過來）</summary>
    /// <param name="one">vw_grant 的 catalog 那一列</param>
    private static asset_registry Row(vw_grant one) => new()
    {
        id = one.asset_id.GetValueOrDefault(),
        type = string.Concat(one.asset_type),
        code = one.code,
        title = string.Concat(one.title),
        url = one.url,
        parent_code = one.parent_code,
        icon = one.icon,
        sort_order = one.sort_order,
        short_title = one.short_title,
        is_pinned = one.is_pinned.GetValueOrDefault(),
        is_active = one.is_active.GetValueOrDefault(),
        is_public = one.is_public.GetValueOrDefault(),
    };

    /// <summary>是不是目錄管理自己，或它上面的某一層：動了它就沒有人進得來這一頁</summary>
    /// <param name="rows">整份目錄，照順序</param>
    /// <param name="one">要改的那一項</param>
    private static bool Guards(List<vw_grant> rows, vw_grant? one)
    {
        var self = rows.FirstOrDefault(row => row.url == SelfUrl);
        return self != null && one != null && rows.Where(row => row.seat <= self.seat && row.depth <= self.depth).GroupBy(row => row.depth).Any(level => level.Last().asset_id == one.asset_id);
    }

    /// <summary>左側窄欄圖示下的短名：名稱的前 10 個字</summary>
    /// <param name="title">名稱</param>
    private static string Short(string title) => title[..Math.Min(title.Length, 10)];

    /// <summary>紀錄裡「顯示」的值</summary>
    /// <param name="on">開著</param>
    private static string Shown(bool? on) => new[] { "隱藏中", "功能樹上看得到" }[Convert.ToInt32(on == true)];

    [GeneratedRegex("^[a-z0-9-]{1,50}$")]
    private static partial Regex CodeRule();

    [GeneratedRegex("^[A-Za-z][A-Za-z0-9]*/[A-Za-z][A-Za-z0-9]*$")]
    private static partial Regex UrlRule();

    [GeneratedRegex("^[a-z0-9]+(-[a-z0-9]+)*$")]
    private static partial Regex IconRule();

    #endregion

    #region 模型

    /// <summary>目錄樹要的</summary>
    public class Tree
    {
        /// <summary>每個目錄、畫面一列，照功能選單的順序</summary>
        public List<vw_grant> rows { get; set; } = [];

        /// <summary>整份有幾個目錄</summary>
        public int folders { get; set; }

        /// <summary>整份有幾個畫面</summary>
        public int pages { get; set; }
    }

    /// <summary>設定那一欄要的</summary>
    public class Item
    {
        /// <summary>選到的那一項；目錄是空的時候沒有</summary>
        public List<vw_grant> items { get; set; } = [];

        /// <summary>它的上一層；模組沒有</summary>
        public vw_grant? parent { get; set; }

        /// <summary>它的每一顆按鈕（畫面才有）</summary>
        public List<vw_grant> parts { get; set; } = [];

        /// <summary>畫面能放進的每一個目錄</summary>
        public List<Option> folders { get; set; } = [];
    }

    /// <summary>下拉選單的一個選項</summary>
    public class Option
    {
        /// <summary>值：目錄的代碼</summary>
        public string value { get; set; } = string.Empty;

        /// <summary>顯示的字</summary>
        public string label { get; set; } = string.Empty;
    }

    /// <summary>改了一格送上來的：那一項和它現在的每一格</summary>
    public class SaveInput
    {
        /// <summary>那一項的編號</summary>
        public int id { get; set; }

        /// <summary>名稱</summary>
        public string? title { get; set; }

        /// <summary>Lucide 圖示的英文名稱</summary>
        public string? icon { get; set; }

        /// <summary>[畫面] 放在哪一個目錄：目錄的代碼</summary>
        public string? parent { get; set; }

        /// <summary>[畫面] 網址：控制器/動作</summary>
        public string? url { get; set; }

        /// <summary>[畫面] 權限 ID</summary>
        public string? code { get; set; }

        /// <summary>顯示</summary>
        public bool? shown { get; set; }
    }

    /// <summary>對目錄樹做的一件事</summary>
    public class ActInput
    {
        /// <summary>add-folder、add-page、up、down、drop、remove</summary>
        public string action { get; set; } = string.Empty;

        /// <summary>哪一項的編號（新增畫面是目錄）</summary>
        public int id { get; set; }

        /// <summary>[drop] 放到哪一項上</summary>
        public int target { get; set; }

        /// <summary>[add-folder][add-page] 名稱；[remove] 打出來的名稱</summary>
        public string? name { get; set; }
    }

    #endregion
}
