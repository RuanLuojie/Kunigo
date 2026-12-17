using System.ComponentModel.DataAnnotations;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.WebUtilities;
using Models.Access;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Audit;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>登入這個主題的邏輯：使用者的一個動作一支方法，查、算、寫回依序寫在裡面</summary>
/// <remarks>查、寫與碰外面（Have I Been Pwned）交給 AuthorizeStore，自己不碰資料庫也不碰這一次請求。
/// 密碼由資料庫的 password_matches 用 bcrypt 比對，結果照實寫進 access_key；放行、待核准、鎖住、新裝置都由 vw_access 的 ticket 列算好；登入事件由資料庫在寫進登入那一刻自己記，安全信由 event 庫照偵測規則排，站台不記登入事件也不排信。</remarks>
public class AuthorizeLogic(AuthorizeStore store, BrandStore brands)
{
    #region 登入頁

    /// <summary>打開登入頁：這台瀏覽器拿著的票走到哪一步；沒有票或票沒放行就是登入那一段</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP</param>
    public GatePage Gate(string? secret, string address) =>
        PageOf(store.QueryItem(TicketLogic.Hash(secret), address), false);

    /// <summary>登入：密碼、外洩檢查的結果照實寫成一筆登入；發一張票，票只在這一次的網段算數</summary>
    /// <remarks>密碼不對也照樣寫一筆（鎖住要算次數）；只有密碼對了才去問外洩次數。票根交給瀏覽器，站台只存它的雜湊。</remarks>
    /// <param name="data">表單上的信箱、密碼</param>
    /// <param name="arrival">這一次請求從哪裡來</param>
    /// <param name="cancellationToken">取消</param>
    public async Task<Issued> Login(LoginInput data, Arrival arrival, CancellationToken cancellationToken)
    {
        // 信箱對到、還沒停用或刪除的人：他的 AD；對不到是零筆
        var email = string.Concat(data.account).Trim().ToLowerInvariant();
        var accounts = store.QueryAccount(email);

        // 黑名單上的信箱、信箱的網域、帳號：被擋的不論密碼對錯都不放行
        var blocked = store.QueryBlockList(email, email.Split('@', 2).Skip(1).FirstOrDefault() ?? string.Empty, accounts.Select(row => row.employee_no).FirstOrDefault());

        // 密碼交給資料庫用 bcrypt 比；停用或刪除的人對不到 accounts，照樣算不對
        var matched = store.QueryPasswordMatches(email, string.Concat(data.password)) && accounts.Count > 0;

        // 密碼對了才問外洩次數（Have I Been Pwned，只送雜湊的前 5 碼）
        var leaked = await Task.WhenAll(new[] { data.password }
            .Where(_ => matched && blocked.Count == 0)
            .Select(one => store.QueryLeaked(string.Concat(one), cancellationToken)));

        // 沒過的原因照實寫；空的是都過了
        var reason = new[]
            {
                (Fault: blocked.Count > 0, Text: "blocked"),
                (Fault: !matched, Text: "wrong"),
                (Fault: leaked.Any(count => count > 0), Text: "leaked"),
            }
            .Where(one => one.Fault)
            .Select(one => one.Text)
            .FirstOrDefault();

        // 寫一筆登入：帶這一次的 IP、國家、地點、裝置資訊與票根雜湊（登入事件由資料庫照這一筆自己記）
        var secret = WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32));
        var code = Convert.ToHexString(RandomNumberGenerator.GetBytes(16)).ToLowerInvariant();
        store.InsertAccessKeyList([new access_key
        {
            type = "login",
            code = code,
            owner_no = accounts.Select(row => row.employee_no).FirstOrDefault(),
            email = new string([.. email.Take(255)]),
            leaked = leaked.Select(count => (int?)count).FirstOrDefault(),
            revoked_by = reason,
            ip_address = IPAddress.Parse(arrival.address),
            user_agent = new string([.. string.Concat(arrival.visit.user_agent).Take(512)]),
            country = arrival.visit.country,
            ua_brands = arrival.visit.ua_brands,
            ua_full_version = arrival.visit.ua_full_version,
            platform = arrival.visit.platform,
            platform_version = arrival.visit.platform_version,
            mobile = arrival.visit.mobile,
            model = arrival.visit.model,
            arch = arrival.visit.arch,
            bitness = arrival.visit.bitness,
            city = arrival.visit.city,
            region = arrival.visit.region,
            region_code = arrival.visit.region_code,
            postal_code = arrival.visit.postal_code,
            metro_code = arrival.visit.metro_code,
            continent = arrival.visit.continent,
            latitude = arrival.visit.latitude,
            longitude = arrival.visit.longitude,
            timezone = arrival.visit.timezone,
            secret_hash = TicketLogic.Hash(secret),
        }]);

        // 照 vw_access 算好的那一筆：走到哪一步
        var rows = store.QueryTicket(code);

        return new Issued
        {
            page = PageOf(rows, false),
            secret = rows.Where(row => row.answer == "passed").Select(_ => secret).DefaultIfEmpty(string.Empty).First(),
        };
    }

    /// <summary>第一次使用時用加入碼核准第一台裝置：照實寫一筆核准；加入碼對不對、有沒有用過由 vw_access 算</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP</param>
    /// <param name="joinCode">輸入的加入碼</param>
    public GatePage Join(string? secret, string address, string? joinCode)
    {
        // 這台瀏覽器拿著、還在等核准的那一張票
        var held = store.QueryItem(TicketLogic.Hash(secret), address).Where(row => row.step == "pending" || row.step == "join").ToList();

        // 加入碼只留英數字、大寫，存的是它的 SHA-256
        var clean = new string([.. string.Concat(joinCode).Where(char.IsAsciiLetterOrDigit).Select(char.ToUpperInvariant)]);
        store.InsertAccessKeyList([.. held.Select(row => new access_key
        {
            type = "approve",
            owner_no = row.employee_no,
            target_code = row.code,
            approved_by = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(clean))).ToLowerInvariant(),
        })]);

        // 寫完再查一次：核准了就放行；沒核准還是同一段，帶著加入碼不對（加入的通知由資料庫在寫入時自己排）
        var rows = store.QueryItem(TicketLogic.Hash(secret), address);

        return new[] { PageOf(rows, true) }
            .Select(page => { page.answer = new[] { "join_wrong" }.Where(_ => page.screen == "Join").DefaultIfEmpty(page.answer).First(); return page; })
            .First();
    }

    /// <summary>登出：這台瀏覽器拿著的票寫一筆撤銷，放行過的、還在等核准的都結束</summary>
    /// <param name="secret">票根 Cookie 的值</param>
    /// <param name="address">這一次請求的 IP</param>
    public void Logout(string? secret, string address) =>
        store.InsertAccessKeyList([.. store.QueryItem(TicketLogic.Hash(secret), address)
            .Select(row => new access_key { type = "revoke", owner_no = row.employee_no, target_code = row.code, revoked_by = "logout" })]);

    #endregion

    #region 設定密碼

    /// <summary>打開設定密碼頁：連結還能用就寫他的公司信箱；用過、過期、重發過、人員停用刪除了就只寫原因</summary>
    /// <param name="code">連結上的權杖</param>
    public SetupPage Setup(string? code)
    {
        var clean = new string([.. string.Concat(code).Where(char.IsAsciiHexDigit).Take(64)]);
        var rows = store.QuerySetup(clean);

        return new SetupPage
        {
            code = clean,
            email = string.Concat(rows.Select(row => row.email).FirstOrDefault()),
            gone = rows.Count == 0,
        };
    }

    /// <summary>設定密碼：兩格密碼對了、沒外洩，就交給資料庫換成這一組（連結不能用時資料庫擋下），再用這組信箱密碼登入、用連結核准這台裝置，直接放行</summary>
    /// <param name="data">表單上的權杖、密碼、再輸入一次</param>
    /// <param name="arrival">這一次請求從哪裡來</param>
    /// <param name="cancellationToken">取消</param>
    public async Task<SetupResult> SetUp(SetupInput data, Arrival arrival, CancellationToken cancellationToken)
    {
        // 連結現在能不能用；能用的話是誰
        var code = new string([.. string.Concat(data.code).Where(char.IsAsciiHexDigit).Take(64)]);
        var rows = store.QuerySetup(code);
        var page = new SetupPage { code = code, email = string.Concat(rows.Select(row => row.email).FirstOrDefault()), gone = rows.Count == 0 };
        var password = string.Concat(data.password);

        // 收齊填錯的原因；欄位都對了再問外洩次數（Have I Been Pwned，只送雜湊的前 5 碼）
        page.faults = new[]
        {
            (key: "password", when: password.Length < 6, text: "密碼至少 6 碼"),
            (key: "again", when: password != string.Concat(data.again), text: "兩次密碼不一樣"),
        }.Where(one => one.when && !page.gone).GroupBy(one => one.key).ToDictionary(one => one.Key, one => one.First().text);
        var leaked = page.faults.Count == 0 && !page.gone ? await store.QueryLeaked(password, cancellationToken) : 0;
        new[] { $"這組密碼曾在外洩資料中出現 {leaked} 次，換一組" }.Where(_ => leaked > 0).ToList().ForEach(text => page.faults["password"] = text);

        if (page.gone || page.faults.Count > 0)
        {
            return new SetupResult { page = page };
        }

        // 換密碼：連結這時才不能用（被別人搶先用掉、剛好過期、剛被重發）的，資料庫擋下
        string account;
        try
        {
            account = store.InsertPassword(code, password);
        }
        catch (Npgsql.PostgresException error) when (error.SqlState == Npgsql.PostgresErrorCodes.RaiseException)
        {
            page.gone = true;
            return new SetupResult { page = page };
        }

        // 用這組信箱密碼登入，再用連結核准這台裝置；之前核准過的裝置也照寫一筆，連結從這一筆起算用掉
        var issued = await Login(new LoginInput { account = account, password = password }, arrival, cancellationToken);
        store.InsertAccessKeyList([.. store.QueryItem(TicketLogic.Hash(issued.secret), arrival.address)
            .Select(row => new access_key { type = "approve", owner_no = row.employee_no, target_code = row.code, approved_by = code })]);

        return new SetupResult { page = page, secret = issued.secret, gate = PageOf(store.QueryItem(TicketLogic.Hash(issued.secret), arrival.address), false) };
    }

    #endregion

    #region 第一次使用

    /// <summary>打開第一次使用頁：已經有人員就不開放</summary>
    public bool HasStarted() =>
        store.QueryStarted();

    /// <summary>第一次使用：建公司、管理員角色和第一位人員，寫公司資料，再用這組信箱密碼登入、用加入碼核准這台裝置，直接放行</summary>
    public async Task<StartResult> Start(StartInput data, Arrival arrival, string site, CancellationToken cancellationToken)
    {
        var page = new StartPage
        {
            company = string.Concat(data.company).Trim(),
            domain = string.Concat(data.domain).Trim().ToLowerInvariant(),
            name = string.Concat(data.name).Trim(),
            email = string.Concat(data.email).Trim().ToLowerInvariant(),
        };
        var password = string.Concat(data.password);

        page.faults = new[]
        {
            (key: "company", when: page.company == string.Empty, text: "要填公司名稱"),
            (key: "domain", when: !System.Text.RegularExpressions.Regex.IsMatch(page.domain, @"^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$"), text: "公司網域的格式不對，例：example.com"),
            (key: "name", when: page.name == string.Empty, text: "要填你的名字"),
            (key: "email", when: !new EmailAddressAttribute().IsValid(page.email) || page.email == string.Empty, text: "信箱的格式不對，例：you@example.com"),
            (key: "password", when: password.Length < 6, text: "密碼至少 6 碼"),
            (key: "again", when: password != string.Concat(data.again), text: "兩次密碼不一樣"),
        }.Where(one => one.when).GroupBy(one => one.key).ToDictionary(one => one.Key, one => one.First().text);

        var leaked = page.faults.Count == 0 ? await store.QueryLeaked(password, cancellationToken) : 0;
        new[] { $"這組密碼曾在外洩資料中出現 {leaked} 次，換一組" }.Where(_ => leaked > 0).ToList().ForEach(text => page.faults["password"] = text);

        if (page.faults.Count > 0)
        {
            return new StartResult { page = page };
        }

        var owner = store.InsertStart(page.company, page.domain, page.name, page.email, password);
        if (owner == string.Empty)
        {
            return new StartResult { page = page };
        }

        brands.InsertBrandList([new Models.Mail.brand
        {
            name = page.company,
            domain = page.domain,
            support_email = page.email,
            sender = $"{page.company} <noreply@{page.domain}>",
            site = site,
        }]);

        var code = store.InsertJoinCode(owner, DateTime.UtcNow.AddMinutes(10));
        var issued = await Login(new LoginInput { account = page.email, password = password }, arrival, cancellationToken);
        var gate = Join(issued.secret, arrival.address, code);

        return new StartResult { page = page, secret = issued.secret, gate = gate };
    }

    #endregion

    #region 登出所有裝置

    /// <summary>登出所有裝置（通知信上「不是我」）：信上的權杖對到的那一位，記一列 logout_all；他每一張票、每一把裝置金鑰從此都不算數（vw_access 算），通知信由資料庫在寫入時自己排。同一個權杖按過就不再記，照樣回已登出</summary>
    /// <param name="token">信上的權杖</param>
    public NotMePage LogoutAll(string? token)
    {
        // 權杖只留十六進位；對到的那一位，與這個權杖按過了沒
        var clean = new string([.. string.Concat(token).Where(char.IsAsciiHexDigit).Take(64)]);
        var rows = store.QueryNotice(clean);
        var owner = rows.Select(row => row.employee_no).OfType<string>().Take(1).ToList();
        var done = rows.Any(row => row.type == "logout_all" && row.code == clean);

        // 記一列 logout_all
        store.InsertAccessKeyList([.. owner.Where(_ => !done).Select(one => new access_key { type = "logout_all", owner_no = one, code = clean })]);

        return new NotMePage
        {
            token = clean,
            answer = owner.Select(_ => "logged_out").DefaultIfEmpty("invalid").First(),
        };
    }

    #endregion

    #region 運算

    /// <summary>這一張票的那一列換成登入頁的哪一段：放行了是 Done，待核准是 Pending，第一台裝置是 Join，被撤銷或拒絕是 Revoked，其他都是 Login</summary>
    /// <param name="rows">vw_access 的那一張票；沒有是零筆</param>
    /// <param name="join">還在等核准的也畫 Join（第一次使用用加入碼核准時）</param>
    private static GatePage PageOf(IReadOnlyList<vw_access> rows, bool join) =>
        rows.Take(1)
            .Select(row => new GatePage
            {
                screen = new[]
                    {
                        (On: row.step == "done" && row.active == true, Screen: "Done"),
                        (On: row.step == "join" || (row.step == "pending" && join), Screen: "Join"),
                        (On: row.step == "pending", Screen: "Pending"),
                        (On: row.answer == "revoked", Screen: "Revoked"),
                        (On: true, Screen: "Login"),
                    }
                    .First(one => one.On).Screen,
                answer = string.Concat(row.answer),
                email = string.Concat(row.email),
                remaining = row.remaining.GetValueOrDefault(),
                leaked = row.leaked.GetValueOrDefault(),
                match_number = row.match_number.GetValueOrDefault(),
                waiting = row.step == "pending",
            })
            .DefaultIfEmpty(new GatePage { screen = "Login" })
            .First();

    #endregion

    #region 模型

    /// <summary>登入表單送上來的那一份；留白的格子是 null</summary>
    public class LoginInput
    {
        /// <summary>公司信箱；長度照資料表欄位的定義</summary>
        [StringLength(255)]
        public string? account { get; set; }

        /// <summary>密碼</summary>
        [StringLength(200)]
        public string? password { get; set; }
    }

    /// <summary>這一次請求從哪裡來：Controller 從請求讀好交下來</summary>
    public class Arrival
    {
        /// <summary>這一次請求的 IP（TicketLogic.Address 寫成的字）</summary>
        public string address { get; set; } = string.Empty;

        /// <summary>這一次請求送來的每一項（瀏覽器、國家、地點這些）</summary>
        public AuditLogic.Visit visit { get; set; } = new();
    }

    /// <summary>登入頁要畫的那一段</summary>
    public class GatePage
    {
        /// <summary>哪一段：Login、Pending、Join、Done（放行，Controller 轉走不畫）</summary>
        public string screen { get; set; } = "Login";

        /// <summary>上一次登入的回覆種類：passed 或沒過的原因（vw_access 的 answer）；加入碼不對是 join_wrong</summary>
        public string answer { get; set; } = string.Empty;

        /// <summary>上一次輸入的信箱</summary>
        public string email { get; set; } = string.Empty;

        /// <summary>這一次之後還能試幾次</summary>
        public int remaining { get; set; }

        /// <summary>密碼在外洩資料中出現的次數</summary>
        public int leaked { get; set; }

        /// <summary>核准時要在已登入的裝置選出的數字</summary>
        public int match_number { get; set; }

        /// <summary>這一位已經有登入過的裝置，可以改由那一台核准（不是第一台裝置）</summary>
        public bool waiting { get; set; }
    }

    /// <summary>登入的結果</summary>
    public class Issued
    {
        /// <summary>登入頁接著要畫的那一段</summary>
        public GatePage page { get; set; } = new();

        /// <summary>交給瀏覽器的票根；沒過是空的</summary>
        public string secret { get; set; } = string.Empty;

    }


    /// <summary>設定密碼頁送上來的那一份；留白的格子是 null</summary>
    public class SetupInput
    {
        /// <summary>連結上的權杖</summary>
        [StringLength(64)]
        public string? code { get; set; }

        /// <summary>密碼</summary>
        [StringLength(200)]
        public string? password { get; set; }

        /// <summary>再輸入一次密碼</summary>
        [StringLength(200)]
        public string? again { get; set; }
    }

    /// <summary>設定密碼頁要畫的：連結能不能用、他的公司信箱、每一個欄位的錯</summary>
    public class SetupPage
    {
        /// <summary>連結上的權杖</summary>
        public string code { get; set; } = string.Empty;

        /// <summary>他的公司信箱</summary>
        public string email { get; set; } = string.Empty;

        /// <summary>連結不能用了（用過、過期、重發過、人員停用刪除了）</summary>
        public bool gone { get; set; }

        /// <summary>每一個欄位的錯：鍵是欄位名稱；沒有錯是空的</summary>
        public Dictionary<string, string> faults { get; set; } = [];
    }

    /// <summary>設定密碼的結果</summary>
    public class SetupResult
    {
        /// <summary>沒設成時再畫一次的那一頁</summary>
        public SetupPage page { get; set; } = new();

        /// <summary>交給瀏覽器的票根；沒設成是空的</summary>
        public string secret { get; set; } = string.Empty;

        /// <summary>登入、核准之後走到哪一段</summary>
        public GatePage gate { get; set; } = new();
    }

    /// <summary>第一次使用頁送上來的那一份；留白的格子是 null</summary>
    public class StartInput
    {
        /// <summary>公司名稱</summary>
        [StringLength(100)]
        public string? company { get; set; }

        /// <summary>公司網域</summary>
        [StringLength(253)]
        public string? domain { get; set; }

        /// <summary>你的名字</summary>
        [StringLength(100)]
        public string? name { get; set; }

        /// <summary>公司信箱</summary>
        [StringLength(255)]
        public string? email { get; set; }

        /// <summary>密碼</summary>
        [StringLength(200)]
        public string? password { get; set; }

        /// <summary>再輸入一次密碼</summary>
        [StringLength(200)]
        public string? again { get; set; }
    }

    /// <summary>第一次使用頁要畫的：已經填的字和每一個欄位的錯</summary>
    public class StartPage
    {
        /// <summary>公司名稱</summary>
        public string company { get; set; } = string.Empty;

        /// <summary>公司網域</summary>
        public string domain { get; set; } = string.Empty;

        /// <summary>你的名字</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>公司信箱</summary>
        public string email { get; set; } = string.Empty;

        /// <summary>每一個欄位的錯：鍵是欄位名稱；沒有錯是空的</summary>
        public Dictionary<string, string> faults { get; set; } = [];
    }

    /// <summary>第一次使用的結果</summary>
    public class StartResult
    {
        /// <summary>沒建成時再畫一次的那一頁</summary>
        public StartPage page { get; set; } = new();

        /// <summary>交給瀏覽器的票根；沒建成是空的</summary>
        public string secret { get; set; } = string.Empty;

        /// <summary>登入、核准之後走到哪一段</summary>
        public GatePage gate { get; set; } = new();
    }

    /// <summary>「登出所有裝置」頁</summary>
    public class NotMePage
    {
        /// <summary>信上的權杖</summary>
        public string token { get; set; } = string.Empty;

        /// <summary>結果：空的是還沒按，logged_out 都登出了，invalid 連結無效</summary>
        public string answer { get; set; } = string.Empty;
    }

    #endregion
}
