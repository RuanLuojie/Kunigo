using System.ComponentModel.DataAnnotations;
using System.Text.Json.Nodes;
using Models.Mail;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using EdgeDb = Models.Edge;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>監控台的設定：IT 看、改 Kunigo 接的外部服務（Mail、Cloudflare）和公司資料，存了就生效</summary>
/// <remarks>每個服務的設定是它自己那一庫的一列或幾列；密碼、金鑰、權杖寫進 secret_plain，資料庫在寫入的那一刻鎖起來。
/// 畫面上看不到存好的密碼、金鑰、權杖，只看得到有沒有設；留空就不更換，所以改一列時從它現在的樣子整列帶過來。
/// 這一頁照控制台：Mail、Cloudflare、公司固定三塊，一個服務一列帶著它的狀態和設定，每存一次記一筆紀錄；紀錄裡密碼、金鑰、權杖不寫值，只寫「已更換」。</remarks>
public class SettingsLogic(SettingsStore store, BrandStore brands, ChangeStore changes, AuditStore audit)
{
    /// <summary>這一頁的紀錄在 vw_change 的 page</summary>
    private const string PageKey = "service";

    /// <summary>畫面上的時間用台北時間</summary>
    private static readonly TimeZoneInfo Taipei = TimeZoneInfo.FindSystemTimeZoneById("Asia/Taipei");

    #region 設定

    /// <summary>打開設定：每個寄件服務、Cloudflare 現在的設定（密碼、金鑰、權杖只說有沒有設）</summary>
    public Board Open()
    {
        // 兩庫的連線資訊各讀一次
        var senders = store.QuerySenders();
        var cloudflare = store.QueryEdgeConnections().Where(row => row.type == "cloudflare").ToList();
        var brand = brands.QueryBrand();

        // 攤成畫面要的形狀
        var board = new Board
        {
            senders = [.. senders.Select(row => new SenderRow
            {
                id = row.id.GetValueOrDefault(),
                type = string.Concat(row.type),
                name = string.Concat(row.name),
                host = string.Concat(row.host),
                port = row.port.GetValueOrDefault(587),
                username = string.Concat(row.username),
                has_secret = !string.IsNullOrEmpty(row.secret),
                is_active = row.is_active == true,
                updated_at = row.updated_at,
            })],
            cloudflare = [.. cloudflare.Select(row => new CloudflareRow
            {
                id = row.id.GetValueOrDefault(),
                has_secret = !string.IsNullOrEmpty(row.secret),
                account_id = Setting(row.settings, "account_id"),
                block_list_id = Setting(row.settings, "block_list_id"),
                block_rule_ref = Setting(row.settings, "block_rule_ref"),
                detect_rule_ref = Setting(row.settings, "detect_rule_ref"),
                is_active = row.is_active == true,
                updated_at = row.updated_at,
            })],
            brand = new BrandRow
            {
                id = brand?.id ?? 0,
                name = string.Concat(brand?.name),
                domain = string.Concat(brand?.domain),
                support_email = string.Concat(brand?.support_email),
                sender = string.Concat(brand?.sender),
                site = string.Concat(brand?.site),
                updated_at = brand?.updated_at,
            },
        };

        // 每個服務現在接上了沒、清單上寫的狀態、上次修改的時間
        var first = board.senders.Where(one => one.is_active).Take(1).ToList();
        board.services =
        [
            new ServiceRow
            {
                key = "mail", name = "寄信", note = "寄出站台的每一封信", icon = "mail",
                live = first.Count > 0,
                state = first.Select(one => "優先使用 " + one.name).DefaultIfEmpty("沒有啟用的寄件服務").First(),
                updated_at = board.senders.Max(one => one.updated_at),
            },
            new ServiceRow
            {
                key = "cf", name = "資安", note = "連接 Cloudflare：黑名單同步、公司信箱轉寄", icon = "cloud",
                live = board.cloudflare.Any(one => one.is_active && one.has_secret),
                state = board.cloudflare.Where(one => one.has_secret).Select(one => new[] { "停用", "啟用中" }[Convert.ToInt32(one.is_active)]).DefaultIfEmpty("未連接").First(),
                updated_at = board.cloudflare.Select(one => one.updated_at).FirstOrDefault(),
            },
            new ServiceRow
            {
                key = "company", name = "公司", note = "信和支援頁上寫的公司名稱、客服信箱、站台網址", icon = "building-2",
                live = board.brand.id > 0,
                state = new[] { board.brand.name }.Where(name => name != string.Empty).DefaultIfEmpty("還沒設定").First(),
                updated_at = board.brand.updated_at,
            },
        ];
        return board;
    }

    /// <summary>功能區塊：三塊一個一列，帶著各自現在的狀態</summary>
    /// <param name="at">工作區現在開著的那一個服務：mail、cf、company</param>
    public Picks OpenPicks(string? at) =>
        new() { at = string.Concat(at), services = Open().services };

    /// <summary>打開 Mail 的設定：每一個寄件服務，和新增時用的一個空白寄件服務</summary>
    public MailForm OpenMail()
    {
        // 現在的設定
        var board = Open();

        // 攤成表單要的形狀：每一個寄件服務帶著它在表單裡的代號
        return new MailForm
        {
            service = board.services.First(one => one.key == "mail"),
            order = string.Join(",", board.senders.Select(one => one.id)),
            senders = [.. board.senders.Select(one => new SenderItem { key = string.Concat(one.id), row = one })],
            fresh = new SenderItem { key = "__key__", open = true, row = new SenderRow { type = "resend", port = 587, is_active = true } },
        };
    }

    /// <summary>打開 Cloudflare 的設定：存好的那一列；四個下拉選單先只列存好的值、不能選，選項由畫面再跟 Cloudflare 讀</summary>
    public CloudflareForm OpenCloudflare()
    {
        // 現在的設定
        var board = Open();
        var row = board.cloudflare.DefaultIfEmpty(new CloudflareRow()).First();

        return new CloudflareForm
        {
            service = board.services.First(one => one.key == "cf"),
            row = row,
            options = new CloudflareOptions
            {
                locked = true,
                account = Choice(row.account_id, row.account_id, Only(row.account_id)),
                list = Choice(row.block_list_id, row.block_list_id, Only(row.block_list_id)),
                block = Choice(row.block_rule_ref, row.block_rule_ref, Only(row.block_rule_ref)),
                detect = Choice(row.detect_rule_ref, row.detect_rule_ref, Only(row.detect_rule_ref)),
            },
        };
    }

    /// <summary>打開公司資料：存好的那一列；沒設過是空的一列</summary>
    public BrandForm OpenBrand()
    {
        var board = Open();
        return new BrandForm { service = board.services.First(one => one.key == "company"), row = board.brand };
    }

    /// <summary>一個服務最新的五筆紀錄，新的在上面</summary>
    /// <param name="id">哪一個服務：mail、cf</param>
    public LogBoard OpenLog(string? id)
    {
        // 這個服務的名稱，和它最新的五筆紀錄
        var name = Open().services.Where(one => one.key == id).Select(one => one.name).DefaultIfEmpty(string.Empty).First();
        var sheet = PageData.LogLines(changes.QueryChangeItems(PageData.LogSearch(PageKey, new PageData.LogFind { kind = PageKey, no = string.Concat(id), take = 5 })));

        // 標題旁的字：紀錄比列出來的多才寫幾筆；每一筆寫成一行：做了什麼、改了哪些欄位
        return new LogBoard
        {
            caption = name + new[] { $" 最新 {sheet.rows.Count} 筆，共 {sheet.total} 筆" }.Where(_ => sheet.total > sheet.rows.Count).DefaultIfEmpty(string.Empty).First(),
            rows = [.. sheet.rows.Select(one => new LogRow
            {
                at = one.at,
                who = one.who,
                text = one.act + string.Concat(new[] { "：" + string.Join("；", one.notes) }.Where(_ => one.notes.Count > 0)),
            })],
        };
    }

    /// <summary>存 Mail：送來的清單就是存好之後的樣子，照清單的順序試；清單裡沒有的寄件服務刪掉</summary>
    /// <param name="rows">畫面上的每一個寄件服務，照順序</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> SaveMail(IReadOnlyList<SenderInput> rows, string actorNo, CancellationToken cancellationToken)
    {
        // 現在的每一個寄件服務，和送來的每一列要寫的金鑰（填了用填的；留空、種類沒換就用存好的）
        var current = store.QuerySenders();
        var kept = rows.Select(row => new { row, secret = Secret(row.secret, current.Where(one => one.id == row.id && one.type == row.type).Select(one => one.secret).FirstOrDefault()) }).ToList();
        var noHost = rows.Where(row => row.type == "smtp" && string.IsNullOrWhiteSpace(row.host)).Select(row => row.name).ToList();
        var noKey = kept.Where(one => one.row.type == "resend" && one.secret == string.Empty).Select(one => one.row.name).ToList();

        // 寫不成的原因
        var reasons = new[]
        {
            (when: rows.Any(row => row.id != 0 && current.All(one => one.id != row.id)), text: "有寄件服務已被其他人移除，重新整理後再修改"),
            (when: rows.Any(row => string.IsNullOrWhiteSpace(row.name)), text: "每一個寄件服務都要有名稱"),
            (when: rows.Any(row => row.type is not ("resend" or "smtp")), text: "種類只能選 Resend 或 SMTP"),
            (when: noHost.Count > 0, text: $"「{string.Join("」「", noHost)}」要填主機"),
            (when: rows.Any(row => row.type == "smtp" && row.port is not (587 or 465)), text: "SMTP 的埠只能選 587 或 465"),
            (when: noKey.Count > 0, text: $"「{string.Join("」「", noKey)}」要填 API 金鑰"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 照清單的順序整列寫回
        store.InsertSenderList([.. kept.Select((one, index) => new sender
        {
            id = one.row.id,
            type = one.row.type,
            position = index + 1,
            name = one.row.name.Trim(),
            host = new[] { one.row.host?.Trim() }.Where(_ => one.row.type == "smtp").FirstOrDefault(),
            port = new[] { one.row.port }.Where(_ => one.row.type == "smtp").FirstOrDefault(),
            username = new[] { one.row.username?.Trim() }.Where(value => one.row.type == "smtp" && !string.IsNullOrEmpty(value)).FirstOrDefault(),
            secret_plain = new[] { one.secret }.Where(value => value != string.Empty).FirstOrDefault(),
            is_active = one.row.is_active,
            updated_at = DateTime.UtcNow,
        })]);

        // 清單裡沒有的刪掉
        store.DeleteSenderList([.. current.Select(one => one.id.GetValueOrDefault()).Except(rows.Select(row => row.id))]);

        // 記一筆紀錄：有哪些寄件服務和順序、每一個改了哪些欄位；金鑰、密碼不寫值
        var kind = (string? type) => new Dictionary<string, string> { ["resend"] = "Resend", ["smtp"] = "SMTP" }.GetValueOrDefault(string.Concat(type), string.Concat(type));
        var onOff = (bool on) => new[] { "停用", "啟用" }[Convert.ToInt32(on)];
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, "mail", "寄信", "update",
        [
            new PageData.Change { name = "寄件服務", from = string.Join("、", current.Select(one => one.name)), to = string.Join("、", rows.Select(row => row.name.Trim())) },
            .. rows.SelectMany(row => current.Where(old => old.id == row.id).SelectMany(old => new[]
            {
                new PageData.Change { name = $"{row.name.Trim()} 的名稱", from = string.Concat(old.name), to = row.name.Trim() },
                new PageData.Change { name = $"{row.name.Trim()} 的種類", from = kind(old.type), to = kind(row.type) },
                new PageData.Change { name = $"{row.name.Trim()} 的主機", from = string.Concat(old.host), to = string.Concat(new[] { row.host?.Trim() }.Where(_ => row.type == "smtp").FirstOrDefault()) },
                new PageData.Change { name = $"{row.name.Trim()} 的埠", from = string.Concat(old.port), to = string.Concat(new[] { row.port }.Where(_ => row.type == "smtp").FirstOrDefault()) },
                new PageData.Change { name = $"{row.name.Trim()} 的帳號", from = string.Concat(old.username), to = string.Concat(new[] { row.username?.Trim() }.Where(_ => row.type == "smtp").FirstOrDefault()) },
                new PageData.Change { name = $"{row.name.Trim()} 的啟用", from = onOff(old.is_active == true), to = onOff(row.is_active) },
            })),
            .. rows.Where(row => !string.IsNullOrWhiteSpace(row.secret)).Select(row => new PageData.Change { name = $"{row.name.Trim()} 的{new Dictionary<string, string> { ["resend"] = " API 金鑰", ["smtp"] = "密碼" }.GetValueOrDefault(row.type, "金鑰")}", to = "已更換" }),
        ])], cancellationToken);

        return PageData.Answer.Success("已儲存", "mail", "寄信");
    }

    /// <summary>存公司資料：整列換成送來的值</summary>
    /// <param name="input">畫面上的公司資料</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> SaveBrand(BrandInput input, string actorNo, CancellationToken cancellationToken)
    {
        var now = brands.QueryBrand();
        var name = string.Concat(input.name).Trim();
        var support = string.Concat(input.support_email).Trim();
        var site = string.Concat(input.site).Trim().TrimEnd('/');

        // 寫不成的原因
        var reasons = new[]
        {
            (when: name == string.Empty, text: "要填公司名稱"),
            (when: support != string.Empty && !new EmailAddressAttribute().IsValid(support), text: "客服信箱的格式不對，例：support@example.com"),
            (when: site != string.Empty && !(Uri.TryCreate(site, UriKind.Absolute, out var uri) && uri.Scheme is "https" or "http"), text: "站台網址要是 https:// 或 http:// 開頭的完整網址"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 整列寫回
        var row = new brand
        {
            id = now?.id ?? 0,
            name = name,
            domain = new[] { string.Concat(input.domain).Trim() }.Where(value => value != string.Empty).FirstOrDefault(),
            support_email = new[] { support }.Where(value => value != string.Empty).FirstOrDefault(),
            sender = new[] { string.Concat(input.sender).Trim() }.Where(value => value != string.Empty).FirstOrDefault(),
            site = new[] { site }.Where(value => value != string.Empty).FirstOrDefault(),
            updated_at = DateTime.UtcNow,
        };
        brands.InsertBrandList([row]);

        // 記一筆紀錄
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, "company", "公司", "update",
        [
            new PageData.Change { name = "公司名稱", from = string.Concat(now?.name), to = row.name },
            new PageData.Change { name = "公司網域", from = string.Concat(now?.domain), to = string.Concat(row.domain) },
            new PageData.Change { name = "客服信箱", from = string.Concat(now?.support_email), to = string.Concat(row.support_email) },
            new PageData.Change { name = "通知信的寄件人", from = string.Concat(now?.sender), to = string.Concat(row.sender) },
            new PageData.Change { name = "站台網址", from = string.Concat(now?.site), to = string.Concat(row.site) },
        ])], cancellationToken);

        return PageData.Answer.Success("已儲存", "company", "公司");
    }

    /// <summary>Cloudflare 的四個下拉選單：用權杖從 Cloudflare 讀回帳號，和選到的帳號底下的 IP 清單、每個網域的 WAF 自訂規則</summary>
    /// <param name="input">畫面上的 Cloudflare 設定：權杖留空就用存好的；下拉選單沒送上來的用存好的</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<CloudflareOptions> ReadCloudflare(CloudflareInput input, CancellationToken cancellationToken)
    {
        // 現在存的那一列，和畫面上選著的值
        var now = store.QueryEdgeConnections().FirstOrDefault(row => row.type == "cloudflare");
        var token = Secret(input.secret, now?.secret);
        var api = new[] { now?.url }.Where(url => !string.IsNullOrWhiteSpace(url)).Select(url => url!).DefaultIfEmpty(SettingsStore.CloudflareApi).First();
        var saved = (account: Setting(now?.settings, "account_id"), list: Setting(now?.settings, "block_list_id"), block: Setting(now?.settings, "block_rule_ref"), detect: Setting(now?.settings, "detect_rule_ref"));
        var chosen = (account: input.account_id ?? saved.account, list: input.block_list_id ?? saved.list, block: input.block_rule_ref ?? saved.block, detect: input.detect_rule_ref ?? saved.detect);

        // 讀不到時的樣子：四個下拉選單只列選著的值、不能選，上面寫原因
        var unread = (string kind, string message) => new CloudflareOptions
        {
            kind = kind,
            message = message,
            locked = true,
            account = Choice(chosen.account, saved.account, Only(chosen.account)),
            list = Choice(chosen.list, saved.list, Only(chosen.list)),
            block = Choice(chosen.block, saved.block, Only(chosen.block)),
            detect = Choice(chosen.detect, saved.detect, Only(chosen.detect)),
        };

        // 還沒有權杖：沒得讀
        if (token == string.Empty)
        {
            return unread("info", "先填 API 權杖，下面的選項才讀得出來");
        }

        // 帳號；讀不到就是權杖不對
        var accounts = await store.QueryCloudflare(api, token, "/accounts?per_page=50", cancellationToken);
        if (accounts?["result"] is not JsonArray accountList)
        {
            return unread("error", "Cloudflare 讀不到這把權杖，確認權杖沒有打錯、權限都有勾選");
        }

        // 選到的帳號：畫面上選的，再來是存好的，再來是第一個；選單上寫名稱，沒有名稱寫編號
        var named = (JsonNode? one) => new Option { id = Text(one, "id"), name = new[] { Text(one, "name"), Text(one, "id") }.Where(text => text != string.Empty).DefaultIfEmpty(string.Empty).First() };
        var options = accountList.Select(named).ToList();
        var account = new[] { chosen.account, saved.account }
            .Where(id => options.Any(one => one.id == id))
            .Select(id => id!)
            .Concat(options.Select(one => one.id))
            .DefaultIfEmpty(string.Empty)
            .First();

        // 那個帳號底下的 IP 清單
        var lists = await store.QueryCloudflare(api, token, $"/accounts/{Uri.EscapeDataString(account)}/rules/lists", cancellationToken);

        // 那個帳號底下每個網域的 WAF 自訂規則：每個網域用同一個 ref 的算同一條
        var zones = await store.QueryCloudflare(api, token, $"/zones?account.id={Uri.EscapeDataString(account)}&per_page=50", cancellationToken);
        var rules = new List<Option>();
        foreach (var zone in (zones?["result"] as JsonArray ?? []).Select(one => Text(one, "id")))
        {
            var ruleset = await store.QueryCloudflare(api, token, $"/zones/{Uri.EscapeDataString(zone)}/rulesets/phases/http_request_firewall_custom/entrypoint", cancellationToken);
            rules.AddRange((ruleset?["result"]?["rules"] as JsonArray ?? []).Select(one => new Option { id = Text(one, "ref"), name = Text(one, "ref") }));
        }

        // 四個下拉選單：選著的值不在讀回來的選項裡，照樣選著它、寫「（Cloudflare 上找不到）」
        var found = rules.Where(one => one.id != string.Empty).DistinctBy(one => one.id).ToList();
        return new CloudflareOptions
        {
            kind = "success",
            message = "選項是用權杖從 Cloudflare 讀回來的",
            account = Choice(account, saved.account, options),
            list = Choice(chosen.list, saved.list, [.. (lists?["result"] as JsonArray ?? []).Where(one => Text(one, "kind") == "ip").Select(named)]),
            block = Choice(chosen.block, saved.block, found),
            detect = Choice(chosen.detect, saved.detect, found),
        };
    }

    /// <summary>存 Cloudflare：新填的權杖先拿去 Cloudflare 讀得到才存；權杖留空就用存好的</summary>
    /// <param name="input">畫面上的 Cloudflare 設定</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public async Task<PageData.Answer> SaveCloudflare(CloudflareInput input, string actorNo, CancellationToken cancellationToken)
    {
        // 現在存的那一列
        var now = store.QueryEdgeConnections().FirstOrDefault(row => row.type == "cloudflare");
        var token = Secret(input.secret, now?.secret);
        var api = new[] { now?.url }.Where(url => !string.IsNullOrWhiteSpace(url)).Select(url => url!).DefaultIfEmpty(SettingsStore.CloudflareApi).First();

        // 新填的權杖拿去 Cloudflare 讀帳號
        var readable = string.IsNullOrWhiteSpace(input.secret) || await store.QueryCloudflare(api, token, "/accounts?per_page=1", cancellationToken) is not null;

        // 四個下拉選單選的值：沒送上來的維持存好的
        var accountId = input.account_id ?? Setting(now?.settings, "account_id");
        var listId = input.block_list_id ?? Setting(now?.settings, "block_list_id");
        var blockRef = input.block_rule_ref ?? Setting(now?.settings, "block_rule_ref");
        var detectRef = input.detect_rule_ref ?? Setting(now?.settings, "detect_rule_ref");

        // 寫不成的原因
        var reasons = new[]
        {
            (when: input.is_active && token == string.Empty, text: "要填 API 權杖"),
            (when: !readable, text: "Cloudflare 讀不到這把權杖，確認權杖沒有打錯、權限都有勾選"),
            (when: input.is_active && new[] { accountId, listId, blockRef, detectRef }.Any(string.IsNullOrWhiteSpace), text: "帳號、IP 清單、兩條規則都要選"),
        }.Where(one => one.when).Select(one => one.text).ToList();

        if (reasons.Count > 0)
        {
            return PageData.Answer.Error(string.Join("；", reasons));
        }

        // 整列寫回：其他設定照舊，這四個換成選的
        var settings = Settings(now?.settings);
        settings["account_id"] = accountId;
        settings["block_list_id"] = listId;
        settings["block_rule_ref"] = blockRef;
        settings["detect_rule_ref"] = detectRef;
        store.InsertEdgeConnectionList([new EdgeDb.connection
        {
            id = now?.id ?? 0,
            type = "cloudflare",
            name = now?.name ?? "Cloudflare",
            url = now?.url,
            secret_plain = new[] { token }.Where(value => value != string.Empty).FirstOrDefault(),
            settings = settings.ToJsonString(),
            is_active = input.is_active,
            updated_at = DateTime.UtcNow,
        }]);

        // 記一筆紀錄：改了哪些欄位；權杖不寫值
        await audit.InsertEventLogListAsync([PageData.ChangeRow(PageKey, actorNo, "cf", "資安", "update",
        [
            new PageData.Change { name = "啟用", from = new[] { "停用", "啟用" }[Convert.ToInt32(now?.is_active == true)], to = new[] { "停用", "啟用" }[Convert.ToInt32(input.is_active)] },
            .. new[] { input.secret }.Where(value => !string.IsNullOrWhiteSpace(value)).Select(_ => new PageData.Change { name = "權杖", to = "已更換" }),
            new PageData.Change { name = "帳號", from = Setting(now?.settings, "account_id"), to = accountId },
            new PageData.Change { name = "IP 清單", from = Setting(now?.settings, "block_list_id"), to = listId },
            new PageData.Change { name = "擋黑名單的規則", from = Setting(now?.settings, "block_rule_ref"), to = blockRef },
            new PageData.Change { name = "擋請求內容的規則", from = Setting(now?.settings, "detect_rule_ref"), to = detectRef },
        ])], cancellationToken);

        return PageData.Answer.Success("已儲存", "cf", "資安");
    }

    #endregion

    #region 機械動作

    /// <summary>密碼、金鑰、權杖：畫面上填了就用填的，留空就用存好的；都沒有是空字串</summary>
    /// <param name="typed">畫面上填的</param>
    /// <param name="stored">存好的</param>
    private static string Secret(string? typed, string? stored) =>
        new[] { typed?.Trim(), stored }.Where(value => !string.IsNullOrEmpty(value)).Select(value => value!).DefaultIfEmpty(string.Empty).First();

    /// <summary>只有一項的選項：就是那個值自己；空的值沒有選項</summary>
    /// <param name="value">選著的值</param>
    private static List<Option> Only(string value) =>
        [.. new[] { value }.Where(id => id != string.Empty).Select(id => new Option { id = id, name = id })];

    /// <summary>一個下拉選單：選著的值不在選項裡，就把它補在最後面、寫「（Cloudflare 上找不到）」</summary>
    /// <param name="value">選著的值</param>
    /// <param name="was">存好的值</param>
    /// <param name="items">選項</param>
    private static Pick Choice(string value, string was, List<Option> items) => new()
    {
        value = value,
        was = was,
        items = [.. items, .. new[] { value }.Where(id => id != string.Empty && items.All(one => one.id != id)).Select(id => new Option { id = id, name = id + "（Cloudflare 上找不到）" })],
    };

    /// <summary>settings 欄的 JSON 物件，拿來改幾個鍵再寫回；空的、不是 JSON 物件就從空的物件開始</summary>
    /// <param name="json">settings 欄的文字</param>
    private static JsonObject Settings(string? json)
    {
        try
        {
            return string.IsNullOrWhiteSpace(json) ? [] : JsonNode.Parse(json) as JsonObject ?? [];
        }
        catch (System.Text.Json.JsonException)
        {
            return [];
        }
    }

    /// <summary>JSON 文字裡的一個鍵的值；沒有這個鍵、不是 JSON 是空字串</summary>
    /// <param name="json">JSON 文字</param>
    /// <param name="key">鍵</param>
    private static string Setting(string? json, string key) =>
        Text(Settings(json), key);

    /// <summary>JSON 物件裡的一個鍵的文字；沒有是空字串</summary>
    /// <param name="node">JSON 物件</param>
    /// <param name="key">鍵</param>
    private static string Text(JsonNode? node, string key) =>
        node is JsonObject one && one[key] is JsonValue value && value.TryGetValue<string>(out var text) ? text : string.Empty;

    #endregion

    #region 模型

    /// <summary>設定的畫面要的：每個寄件服務、Cloudflare；沒設過的是空清單</summary>
    public class Board
    {
        /// <summary>每一個寄件服務，照試的順序</summary>
        public List<SenderRow> senders { get; set; } = [];

        /// <summary>Cloudflare：一列，沒設過是空的</summary>
        public List<CloudflareRow> cloudflare { get; set; } = [];

        /// <summary>公司資料：沒設過是空的一列</summary>
        public BrandRow brand { get; set; } = new();

        /// <summary>清單上的每一個服務：Mail、Cloudflare、公司</summary>
        public List<ServiceRow> services { get; set; } = [];
    }

    /// <summary>公司資料的表單要的</summary>
    public class BrandForm
    {
        /// <summary>公司這一塊：名稱、用途</summary>
        public ServiceRow service { get; set; } = new();

        /// <summary>存好的那一列；沒設過是空的一列</summary>
        public BrandRow row { get; set; } = new();
    }

    /// <summary>公司資料（brand.vw_brand）</summary>
    public class BrandRow
    {
        /// <summary>編號；沒設過是 0</summary>
        public int id { get; set; }

        /// <summary>公司名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>公司網域</summary>
        public string domain { get; set; } = string.Empty;

        /// <summary>客服信箱</summary>
        public string support_email { get; set; } = string.Empty;

        /// <summary>通知信的寄件人</summary>
        public string sender { get; set; } = string.Empty;

        /// <summary>站台網址</summary>
        public string site { get; set; } = string.Empty;

        /// <summary>上次修改的時間；沒設過是空的</summary>
        public DateTime? updated_at { get; set; }
    }

    /// <summary>公司資料的表單送來的</summary>
    public class BrandInput
    {
        /// <summary>公司名稱</summary>
        [StringLength(100)]
        public string? name { get; set; }

        /// <summary>公司網域</summary>
        [StringLength(255)]
        public string? domain { get; set; }

        /// <summary>客服信箱</summary>
        [StringLength(255)]
        public string? support_email { get; set; }

        /// <summary>通知信的寄件人</summary>
        [StringLength(255)]
        public string? sender { get; set; }

        /// <summary>站台網址</summary>
        [StringLength(255)]
        public string? site { get; set; }
    }

    /// <summary>功能區塊要的：三塊，和工作區現在開著哪一個</summary>
    public class Picks
    {
        /// <summary>工作區現在開著的那一個服務：mail、cf、company</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>每一個服務：Mail、Cloudflare</summary>
        public List<ServiceRow> services { get; set; } = [];
    }

    /// <summary>Mail 的表單要的</summary>
    public class MailForm
    {
        /// <summary>Mail 這個服務：名稱、用途</summary>
        public ServiceRow service { get; set; } = new();

        /// <summary>存好的順序：每一個寄件服務的代號，用逗號接起來</summary>
        public string order { get; set; } = string.Empty;

        /// <summary>每一個寄件服務，照試的順序</summary>
        public List<SenderItem> senders { get; set; } = [];

        /// <summary>新增時用的空白寄件服務</summary>
        public SenderItem fresh { get; set; } = new();
    }

    /// <summary>表單裡的一個寄件服務</summary>
    public class SenderItem
    {
        /// <summary>它在表單裡的代號：存好的是流水號；空白那一個是 __key__，畫面新增時換成新的代號</summary>
        public string key { get; set; } = string.Empty;

        /// <summary>欄位展開著</summary>
        public bool open { get; set; }

        /// <summary>它現在的設定</summary>
        public SenderRow row { get; set; } = new();
    }

    /// <summary>Cloudflare 的表單要的</summary>
    public class CloudflareForm
    {
        /// <summary>Cloudflare 這個服務：名稱、用途</summary>
        public ServiceRow service { get; set; } = new();

        /// <summary>存好的那一列；沒設過是空的一列</summary>
        public CloudflareRow row { get; set; } = new();

        /// <summary>四個下拉選單還沒跟 Cloudflare 讀之前的樣子</summary>
        public CloudflareOptions options { get; set; } = new();
    }

    /// <summary>紀錄區塊要的</summary>
    public class LogBoard
    {
        /// <summary>標題旁的字：哪一個服務、列了幾筆</summary>
        public string caption { get; set; } = string.Empty;

        /// <summary>最新的幾筆，新的在上面</summary>
        public List<LogRow> rows { get; set; } = [];
    }

    /// <summary>一筆紀錄</summary>
    public class LogRow
    {
        /// <summary>時間，台北時間</summary>
        public string at { get; set; } = string.Empty;

        /// <summary>誰做的</summary>
        public string who { get; set; } = string.Empty;

        /// <summary>做了什麼、改了哪些欄位</summary>
        public string text { get; set; } = string.Empty;
    }

    /// <summary>Mail 的表單送來的</summary>
    public class MailInput
    {
        /// <summary>畫面上的每一個寄件服務，照順序</summary>
        public List<SenderInput> senders { get; set; } = [];
    }


    /// <summary>清單上的一個服務：是哪一個、現在接上了沒</summary>
    public class ServiceRow
    {
        /// <summary>mail、cf、company</summary>
        public string key { get; set; } = string.Empty;

        /// <summary>服務的名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>Kunigo 把什麼事交給它</summary>
        public string note { get; set; } = string.Empty;

        /// <summary>圖示的名字（lucide）</summary>
        public string icon { get; set; } = string.Empty;

        /// <summary>接上了：有設好、啟用中</summary>
        public bool live { get; set; }

        /// <summary>現在的狀態，例：優先使用 Resend、啟用中、停用、未連接</summary>
        public string state { get; set; } = string.Empty;

        /// <summary>上次修改的時間；沒設過是空的</summary>
        public DateTime? updated_at { get; set; }
    }

    /// <summary>一個寄件服務（sender.vw_sender）；金鑰只說有沒有設</summary>
    public class SenderRow
    {
        /// <summary>流水號</summary>
        public int id { get; set; }

        /// <summary>resend、smtp</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>清單上顯示的名字</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>[smtp] 主機</summary>
        public string host { get; set; } = string.Empty;

        /// <summary>[smtp] 埠</summary>
        public int port { get; set; }

        /// <summary>[smtp] 帳號</summary>
        public string username { get; set; } = string.Empty;

        /// <summary>密碼或 API 金鑰有沒有設</summary>
        public bool has_secret { get; set; }

        /// <summary>啟用</summary>
        public bool is_active { get; set; }

        /// <summary>最後更新時間</summary>
        public DateTime? updated_at { get; set; }
    }

    /// <summary>Cloudflare（edge 庫 connection.vw_connection 的 cloudflare 那一列）；權杖只說有沒有設</summary>
    public class CloudflareRow
    {
        /// <summary>流水號</summary>
        public int id { get; set; }

        /// <summary>API 權杖有沒有設</summary>
        public bool has_secret { get; set; }

        /// <summary>帳號編號</summary>
        public string account_id { get; set; } = string.Empty;

        /// <summary>IP 清單（黑名單寫入的那一份）編號</summary>
        public string block_list_id { get; set; } = string.Empty;

        /// <summary>擋黑名單那一條自訂規則的 ref</summary>
        public string block_rule_ref { get; set; } = string.Empty;

        /// <summary>擋請求內容那一條自訂規則的 ref</summary>
        public string detect_rule_ref { get; set; } = string.Empty;

        /// <summary>啟用</summary>
        public bool is_active { get; set; }

        /// <summary>最後更新時間</summary>
        public DateTime? updated_at { get; set; }
    }

    public class SenderInput
    {
        /// <summary>流水號；新加的是 0</summary>
        public int id { get; set; }

        /// <summary>resend、smtp</summary>
        [StringLength(20)]
        public string type { get; set; } = string.Empty;

        /// <summary>清單上顯示的名字</summary>
        [StringLength(100)]
        public string name { get; set; } = string.Empty;

        /// <summary>[smtp] 主機</summary>
        [StringLength(255)]
        public string? host { get; set; }

        /// <summary>[smtp] 埠</summary>
        public int? port { get; set; }

        /// <summary>[smtp] 帳號</summary>
        [StringLength(255)]
        public string? username { get; set; }

        /// <summary>密碼或 API 金鑰；留空就不更換</summary>
        [StringLength(500)]
        public string? secret { get; set; }

        /// <summary>啟用</summary>
        public bool is_active { get; set; }
    }

    /// <summary>畫面送來的 Cloudflare 設定；權杖留空就不更換</summary>
    public class CloudflareInput
    {
        /// <summary>API 權杖；留空就不更換</summary>
        [StringLength(500)]
        public string? secret { get; set; }

        /// <summary>帳號編號</summary>
        [StringLength(100)]
        public string? account_id { get; set; }

        /// <summary>IP 清單（黑名單寫入的那一份）編號</summary>
        [StringLength(100)]
        public string? block_list_id { get; set; }

        /// <summary>擋黑名單那一條自訂規則的 ref</summary>
        [StringLength(100)]
        public string? block_rule_ref { get; set; }

        /// <summary>擋請求內容那一條自訂規則的 ref</summary>
        [StringLength(100)]
        public string? detect_rule_ref { get; set; }

        /// <summary>啟用</summary>
        public bool is_active { get; set; }
    }

    /// <summary>下拉選單的一個選項</summary>
    public class Option
    {
        /// <summary>選了存起來的值</summary>
        public string id { get; set; } = string.Empty;

        /// <summary>選單上顯示的字</summary>
        public string name { get; set; } = string.Empty;
    }

    /// <summary>一個下拉選單：選著的值、存好的值、選項</summary>
    public class Pick
    {
        /// <summary>選著的值</summary>
        public string value { get; set; } = string.Empty;

        /// <summary>存好的值</summary>
        public string was { get; set; } = string.Empty;

        /// <summary>選項</summary>
        public List<Option> items { get; set; } = [];
    }

    /// <summary>Cloudflare 的四個下拉選單</summary>
    public class CloudflareOptions
    {
        /// <summary>success＝選項讀回來了；error、info＝讀不到</summary>
        public string kind { get; set; } = "info";

        /// <summary>下拉選單上面寫的那一句：選項從哪裡來，或讀不到的原因</summary>
        public string message { get; set; } = string.Empty;

        /// <summary>不能選：選項還沒讀到</summary>
        public bool locked { get; set; }

        /// <summary>帳號</summary>
        public Pick account { get; set; } = new();

        /// <summary>IP 清單（黑名單寫入的那一份）</summary>
        public Pick list { get; set; } = new();

        /// <summary>擋黑名單的規則</summary>
        public Pick block { get; set; } = new();

        /// <summary>擋請求內容的規則</summary>
        public Pick detect { get; set; } = new();
    }

    #endregion
}
