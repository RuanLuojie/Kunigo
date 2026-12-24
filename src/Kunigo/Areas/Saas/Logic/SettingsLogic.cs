using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Microsoft.AspNetCore.WebUtilities;
using Models.Shared;
using Kunigo.Areas.Saas.Client;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>監控台的設定：管理員看、改 Kunigo 接的寄件服務、Cloudflare、公司資料、雲端機房的清單，管防火牆的規則，存了就生效</summary>
public class SettingsLogic(SettingsStore store, BrandStore brands, SiteStyleStore styles, CloudflareClient cloudflare, ConnectClient connect, ChangeStore changes)
{
    /// <summary>紀錄頁代號：監控台設定的紀錄在 vw_event_log 的 page</summary>
    private const string PageKey = "service";

    /// <summary>Resend 的授權：授權頁、登記、換權杖都在它底下</summary>
    private const string Resend = "https://api.resend.com/oauth";

    /// <summary>Resend 要的權限：只拿寄信</summary>
    private const string ResendScope = "emails:send";

    #region 設定

    /// <summary>設定的卡片：每一個服務現在怎麼樣、按鈕按了做什麼</summary>
    public List<vw_service> OpenPicks() => store.QueryServiceItems();

    /// <summary>寄件服務表單：每一個寄件服務，照試的順序</summary>
    public List<vw_sender> OpenMail() => store.QuerySenderItems();

    /// <summary>Cloudflare 表單：連接的帳號、啟用</summary>
    public vw_connection OpenCloudflare() => store.QueryConnectionItem("cloudflare");

    /// <summary>放上 Cloudflare 的：網域、IP 清單、每個網域的規則和它放上去了沒</summary>
    public List<vw_firewall> OpenWorks() => store.QueryFirewallItems("work");

    /// <summary>防火牆：每一條偵測規則在 Kunigo、Cloudflare 各做什麼</summary>
    public List<vw_firewall> OpenRules() => store.QueryFirewallItems("rule");

    /// <summary>防火牆表單：雲端機房的清單</summary>
    public List<vw_ip_range> OpenClouds() => store.QueryRangeItems("cloud");

    /// <summary>規則表單：管理員改的那一條；新增時是先填好的樣子，已經被別人刪掉的是空的</summary>
    public vw_detection_rule? OpenRule(int id) =>
        id == 0
            ? new vw_detection_rule { id = 0, window_amount = 15, window_unit = 60, max_count = 1, group_by = "ip", blocks = true, hold_amount = 1, hold_unit = 86400 }
            : store.QueryRuleItem(id);

    /// <summary>規則能選的：資料欄位、站台功能、封鎖對象、通知信範本；登記過名稱的功能用登記的</summary>
    public List<Choice> OpenChoices()
    {
        var rows = store.QueryChoiceItems();

        return [.. rows, .. store.QueryApiItems().ExceptBy(rows.Select(row => row.code), row => row.code)];
    }

    /// <summary>存之前先看：管理員還沒存的規則，過去 24 小時符合紀錄和預計封鎖對象</summary>
    public List<Seen> PreviewRule(vw_detection_rule row, bool mails)
    {
        var names = OpenChoices().Where(one => one.kind == "api").ToLookup(one => one.code.Trim('.', ' ').Replace("Controller.", "/"), one => one.name);
        var rows = store.QuerySeenItems(Written(row, mails));
        rows.ForEach(one => one.api_text = names[string.Concat(one.api_text)].FirstOrDefault() ?? one.api_text);

        return rows;
    }

    /// <summary>公司資料表單：存好的公司資料；沒設過是空的</summary>
    public vw_brand? OpenBrand() => brands.QueryBrandItem();

    /// <summary>時區的選項：能選的每一個時區</summary>
    public List<Zone> OpenZones() => brands.QueryZoneItems();

    /// <summary>站台樣式表單：現在的樣式（style），和「改回預設」要換成的 Kunigo 原本的（default）</summary>
    public List<vw_site_style> OpenStyle() =>
        [.. new[] { "style", "default" }.Select(type => styles.QueryStyleItem([new PageQuery.Term { field = nameof(vw_site_style.type), value = type }])!)];

    /// <summary>站台樣式的預覽：還沒儲存的值畫出來的樣子</summary>
    public vw_site_style? PreviewStyle(site_style row) => styles.QueryLook(row);

    /// <summary>服務紀錄：管理員看一個服務最新的五筆紀錄，新的在上面</summary>
    public PageQuery.Found<vw_event_log> OpenLog(string? id) =>
        changes.QueryChangeItems(PageData.LogSearch(PageKey, new vw_event_log { target_no = id }, 0, 5));

    /// <summary>存寄件服務：管理員新增、修改（rows）、只換順序（seats）、移除（gone）的那幾個寄件服務，有一個不行就都不存</summary>
    public PageData.Answer SaveMail(IReadOnlyList<sender> rows, IReadOnlyList<sender> seats, IReadOnlyList<int> gone)
    {
        using var whole = PageData.Whole();
        store.DeleteSenderList(gone);
        store.InsertSenderList(rows);
        store.InsertSeatList(seats);
        whole.Complete();

        return PageData.Answer.Success("已儲存", "mail", "寄信");
    }

    /// <summary>連接：管理員按「連接」，交回要去的對方的授權頁和回來時要對的通行證；Resend 先登記這個站台，Cloudflare 用 Kunigo 登記好的那一個</summary>
    public async Task<ConnectStart> StartConnect(string type, int id, string site, CancellationToken cancellationToken)
    {
        var pass = new ConnectPass
        {
            type = type,
            sender_id = id,
            state = WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32)),
            verifier = WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32)),
        };
        var page = Resend + "/authorize";
        var scope = ResendScope;

        if (type == "cloudflare")
        {
            var held = store.QueryConnectionItem("cloudflare");
            pass.client_id = string.Concat(held.client_id);
            pass.redirect = string.Concat(held.relay_url);
            pass.state += "." + WebEncoders.Base64UrlEncode(Encoding.UTF8.GetBytes(site));
            page = held.auth_url + "/auth";
            scope = string.Concat(held.scope);
        }
        else
        {
            if (id != 0 && store.QuerySenderItem(id)?.type != "resend")
            {
                return new ConnectStart { answer = PageData.Answer.Error("這個寄件服務已經不在了，重新整理後再連接") };
            }

            pass.redirect = site + ConnectClient.Back + "/resend";
            var reply = await connect.Register(Resend + "/register", site, pass.redirect, scope, cancellationToken);
            pass.client_id = string.Concat(reply.body?["client_id"]);
            if (pass.client_id == "")
            {
                return new ConnectStart { answer = PageData.Answer.Error(reply.status == 0 ? "連不上 Resend，等一下再試一次" : "Resend 不接受連接：" + reply.reason) };
            }
        }

        return new ConnectStart
        {
            pass = pass,
            answer = new PageData.Answer
            {
                kind = "success",
                url = QueryHelpers.AddQueryString(page, new Dictionary<string, string?>
                {
                    ["client_id"] = pass.client_id,
                    ["response_type"] = "code",
                    ["redirect_uri"] = pass.redirect,
                    ["scope"] = scope,
                    ["state"] = pass.state,
                    ["code_challenge"] = WebEncoders.Base64UrlEncode(SHA256.HashData(Encoding.ASCII.GetBytes(pass.verifier))),
                    ["code_challenge_method"] = "S256",
                }),
            },
        };
    }

    /// <summary>連上：管理員在對方的頁面同意後回到設定頁，拿授權碼換權杖存起來；Resend 還沒有寄件服務的多一個，Cloudflare 記下是哪一個帳號</summary>
    public async Task<PageData.Answer> LinkConnect(ConnectPass? pass, string? code, string? state, string? error, string? reason, CancellationToken cancellationToken)
    {
        if (pass == null || pass.state != state)
        {
            return PageData.Answer.Error("沒有連接：這一次連接已經過期，再按一次「連接」");
        }

        var edge = pass.type == "cloudflare" ? store.QueryConnectionItem("cloudflare") : null;
        var name = edge == null ? "Resend" : "Cloudflare";
        if (string.IsNullOrEmpty(code))
        {
            return PageData.Answer.Error(error == "access_denied" ? $"沒有連接：在 {name} 沒有同意" : $"{name} 不接受連接：" + (reason ?? error));
        }

        var held = edge != null || pass.sender_id == 0 ? null : store.QuerySenderItem(pass.sender_id);
        if (edge == null && pass.sender_id != 0 && held?.type != "resend")
        {
            return PageData.Answer.Error("這個寄件服務已經不在了，重新整理後再連接");
        }

        var reply = await connect.Exchange((edge?.auth_url ?? Resend) + "/token", pass.client_id, code, pass.redirect, pass.verifier, cancellationToken);
        var token = string.Concat(reply.body?["access_token"]);
        var refresh = string.Concat(reply.body?["refresh_token"]);
        if (token == "" || refresh == "")
        {
            return PageData.Answer.Error(reply.status == 0 ? $"連不上 {name}，等一下再試一次" : $"{name} 不接受連接：" + reply.reason);
        }

        double.TryParse(string.Concat(reply.body?["expires_in"]), out var seconds);
        var until = DateTime.UtcNow.AddSeconds(seconds);

        if (edge != null)
        {
            var accounts = (await cloudflare.Get(edge.url!, token, "/accounts?per_page=50", cancellationToken))?["result"] as JsonArray;
            if (accounts?.Count != 1)
            {
                await connect.Revoke(edge.auth_url + "/revoke", pass.client_id, refresh, cancellationToken);

                return PageData.Answer.Error(accounts == null ? "連不上 Cloudflare，等一下再試一次" : "沒有連接：只能選一個 Cloudflare 帳號，再按一次「連接」");
            }

            store.InsertConnectionList([new connection
            {
                id = edge.grant_id.GetValueOrDefault(),
                type = "grant",
                connection_id = edge.id,
                client_id = pass.client_id,
                scope = string.Concat(reply.body?["scope"]),
                secret_plain = token,
                refresh_plain = refresh,
                cf_account_id = string.Concat(accounts[0]!["id"]),
                cf_account_name = string.Concat(accounts[0]!["name"]),
                linked_at = DateTime.UtcNow,
                expires_at = until,
            }]);

            return PageData.Answer.Success("已連接", "cf", name);
        }

        var box = new sender { type = "resend", name = name, is_active = true };
        if (held == null)
        {
            store.InsertSenderList([box]);
        }

        store.InsertSenderList([new sender
        {
            id = (held?.grant_id).GetValueOrDefault(),
            type = "grant",
            sender_id = held?.id ?? box.id,
            client_id = pass.client_id,
            secret_plain = token,
            refresh_plain = refresh,
            linked_at = DateTime.UtcNow,
            expires_at = until,
        }]);

        return PageData.Answer.Success("已連接", "mail", name);
    }

    /// <summary>存公司資料：管理員存公司資料</summary>
    public PageData.Answer SaveBrand(brand row)
    {
        var held = brands.QueryBrandItem();
        row.id = (held?.id).GetValueOrDefault();
        row.time_zone = string.Concat(row.time_zone ?? held?.time_zone);
        row.name = string.Concat(row.name);
        brands.InsertBrandList([row]);

        return PageData.Answer.Success("已儲存", "company", "公司");
    }

    /// <summary>放一張圖：管理員放一張圖，標誌連同站台做好的各種大小的圖示一起存</summary>
    public PageData.Answer PutPicture(site_style about, IReadOnlyList<site_style> files, string who)
    {
        var code = Guid.NewGuid().ToString("N");
        styles.InsertStyleList([.. files.Select(file => new site_style
        {
            type = "image",
            code = file.code == "picture" ? code : $"{code}-{file.code}",
            content = file.content,
            content_type = file.content_type,
            width = int.TryParse(file.code, out var size) ? size : about.width,
            height = size > 0 ? size : about.height,
            plate_light = about.plate_light,
            plate_dark = about.plate_dark,
            saver_no = who,
        })]);

        return PageData.Answer.Success(string.Empty, code);
    }

    /// <summary>存站台樣式：管理員存站台樣式</summary>
    public PageData.Answer SaveStyle(site_style row, string who)
    {
        row.type = "style";
        row.saver_no = who;
        styles.InsertStyleList([row]);

        return PageData.Answer.Success("已儲存", "style", "站台樣式");
    }

    /// <summary>存 Cloudflare：管理員啟用、停用 Cloudflare</summary>
    public PageData.Answer SaveCloudflare(bool is_active)
    {
        var held = store.QueryConnectionItem("cloudflare");
        store.InsertConnectionList([new connection
        {
            id = held.id.GetValueOrDefault(),
            type = held.type!,
            name = held.name,
            url = held.url,
            auth_url = held.auth_url,
            relay_url = held.relay_url,
            client_id = held.client_id,
            scope = held.scope,
            is_active = is_active,
        }]);

        return PageData.Answer.Success("已儲存", "cf", "Cloudflare");
    }

    /// <summary>存雲端機房：管理員新增（rows）、移除（gone）的那幾家雲端機房，有一家不行就都不存</summary>
    public PageData.Answer SaveClouds(IReadOnlyList<ip_range> rows, IReadOnlyList<long> gone)
    {
        using var whole = PageData.Whole();
        store.DeleteRangeList(gone);
        store.InsertRangeList([.. rows.Select(row => new ip_range { type = "cloud", asn = row.asn, source = "cloud" })]);
        whole.Complete();

        return PageData.Answer.Success("已儲存", "rules", "雲端機房");
    }

    /// <summary>存規則：管理員新增、修改一條偵測規則，表單上沒有的照原本的留著，下一個請求就照新的擋</summary>
    public PageData.Answer SaveRule(vw_detection_rule sent, bool mails)
    {
        var held = store.QueryRuleItem(sent.id.GetValueOrDefault());
        if (sent.id > 0 && held == null)
        {
            return PageData.Answer.Gone();
        }

        var row = Written(sent, mails);
        row.split_by = held?.split_by;
        row.count_by = held?.count_by;
        row.cleared_by = held?.cleared_by;
        row.ipv4_prefix = held?.ipv4_prefix;
        row.ipv6_prefix = held?.ipv6_prefix;
        row.block_by = held?.block_by;
        row.own_count = held?.own_count;
        row.spares_used = held?.spares_used ?? false;
        row.new_device_only = held?.new_device_only ?? false;
        store.InsertRuleList([row]);

        return PageData.Answer.Success("已儲存", string.Concat(row.id), row.title);
    }

    /// <summary>刪除規則：管理員刪掉一條偵測規則，下一個請求就不照它擋</summary>
    public PageData.Answer DeleteRule(int id)
    {
        var held = store.QueryRuleItem(id);
        if (held == null)
        {
            return PageData.Answer.Gone();
        }

        store.DeleteRuleList([id]);

        return PageData.Answer.Success("已刪除", string.Concat(id), held.title);
    }

    /// <summary>選 IP 清單：管理員選一份現有的給 Kunigo 用</summary>
    public PageData.Answer PickList(firewall row)
    {
        row.type = "pick";
        store.InsertFirewallList([row]);

        return PageData.Answer.Success("選好了，正在換成黑名單", "cf", string.Concat(row.list_name));
    }

    #endregion

    /// <summary>規則的列：表單的「幾個單位」換成秒數，沒勾寄信的不帶信</summary>
    private static detection_rule Written(vw_detection_rule row, bool mails) => new()
    {
        id = row.id.GetValueOrDefault(),
        title = string.Concat(row.title),
        condition = string.Concat(row.condition),
        parsed = "[]",
        window_seconds = Seconds(row.window_amount, row.window_unit) ?? 0,
        max_count = row.max_count.GetValueOrDefault(),
        group_by = string.Concat(row.group_by),
        blocks = row.blocks == true,
        hold_seconds = Seconds(row.hold_amount, row.hold_unit),
        notice_code = mails ? string.Concat(row.notice_code) : null,
    };

    /// <summary>秒數：幾個單位、一個單位幾秒乘起來；沒填是空的</summary>
    private static int? Seconds(int? amount, int? unit) =>
        amount == null ? null : (int)Math.Clamp((long)amount * unit.GetValueOrDefault(), int.MinValue, int.MaxValue);

    #region 模型

    /// <summary>連接的通行證：按「連接」那一刻記下的，從對方的頁面回來時拿來對、拿來換權杖</summary>
    public class ConnectPass
    {
        /// <summary>種類：resend、cloudflare</summary>
        public string type { get; set; } = string.Empty;

        /// <summary>寄件服務：[resend] 要連接的那一個寄件服務的流水號；連上才多一個的是 0</summary>
        public int sender_id { get; set; }

        /// <summary>用戶端代號：對方認得的 Kunigo 的代號</summary>
        public string client_id { get; set; } = string.Empty;

        /// <summary>回來的位址：跟對方登記的那一個，換權杖時要一樣</summary>
        public string redirect { get; set; } = string.Empty;

        /// <summary>對號：帶去對方那裡、回來時要一樣的；Cloudflare 的後面接站台網址，中間那一頁照它轉回來</summary>
        public string state { get; set; } = string.Empty;

        /// <summary>驗證碼：換權杖時交給對方對的亂數，去的時候只帶它的雜湊</summary>
        public string verifier { get; set; } = string.Empty;
    }

    /// <summary>連接的開頭：按「連接」之後交回的</summary>
    public class ConnectStart
    {
        /// <summary>回給畫面的：做成了帶要去的授權頁，沒做帶原因</summary>
        public PageData.Answer answer { get; set; } = new();

        /// <summary>通行證：沒做是空的</summary>
        public ConnectPass? pass { get; set; }

        /// <summary>鎖好的通行證：放進瀏覽器的字，10 分鐘內有效；沒做是空字串</summary>
        public string cookie { get; set; } = string.Empty;
    }

    /// <summary>能選的一項：寫規則時的一個資料欄位、一個站台功能、封鎖對象的一種、一封通知信</summary>
    public class Choice
    {
        /// <summary>哪一種：field＝資料欄位；api＝站台功能；group＝封鎖對象；letter＝通知信範本</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>寫進規則的字</summary>
        public string code { get; set; } = string.Empty;

        /// <summary>畫面上的名稱</summary>
        public string name { get; set; } = string.Empty;
    }

    /// <summary>規則存之前看到的一列：一筆符合的紀錄（event），或一個會被擋的對象（source）</summary>
    public class Seen
    {
        /// <summary>哪一種：event、source</summary>
        public string kind { get; set; } = string.Empty;

        /// <summary>這一種共幾筆</summary>
        public long total { get; set; }

        /// <summary>[event] 時間</summary>
        public string? at_text { get; set; }

        /// <summary>[event] IP</summary>
        public string? ip_text { get; set; }

        /// <summary>[event] 帳號</summary>
        public string? who_text { get; set; }

        /// <summary>[event] 站台功能</summary>
        public string? api_text { get; set; }

        /// <summary>[source] 會擋的是哪一個</summary>
        public string? value_text { get; set; }

        /// <summary>[source] 登入過、會被擋到的人</summary>
        public string? people_text { get; set; }
    }

    /// <summary>時區：公司資料能選的一個時區</summary>
    public class Zone
    {
        /// <summary>名稱：例：Asia/Taipei</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>差多久：現在跟世界標準時間差多久，例：UTC+08:00</summary>
        public string offset_text { get; set; } = string.Empty;
    }

    #endregion
}
