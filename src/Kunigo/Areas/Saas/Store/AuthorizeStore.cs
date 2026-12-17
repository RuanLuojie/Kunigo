using Models.Event;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using Models.Access;

namespace Kunigo.Areas.Saas.Store;

/// <summary>登入這個主題唯一碰資料庫與外面的型別</summary>
/// <remarks>讀 access 庫的 vw_access 一支、event 庫的黑名單 vw_block 一支、比對密碼的函式 password_matches 一支，寫只新增 access_key 的事件列；第一次使用時呼叫 person 庫的 principal.start、access 庫的 issue_join_code；本人用設定連結設密碼時呼叫 person 庫的 principal.set_password；安全信由 event 庫照偵測規則排，這裡不寫信。
/// 碰外面的一件：Have I Been Pwned 查密碼外洩過幾次；結果照實交回，判斷在 vw_access。</remarks>
public class AuthorizeStore(AccessDbContext db, EventDbContext events, Models.Person.PersonDbContext person, HttpClient client)
{
    #region 統一的查詢來源

    /// <summary>登入這個主題讀得到的每一列：按登入的人還沒登入，所以是全部，由查詢條件挑</summary>
    private IQueryable<vw_access> ValidRows => db.vw_accesses;

    #endregion

    #region 專用查詢方法

    /// <summary>單一：票根雜湊與 IP 都對到的那一張票（不論走到哪一步）</summary>
    /// <param name="hash">票根的 SHA-256</param>
    /// <param name="address">這一次請求的 IP</param>
    public List<vw_access> QueryItem(byte[] hash, string address) =>
        [.. ValidRows.Where(row => row.type == "ticket" && row.secret_hash == hash && row.ip == address)];

    /// <summary>單一：剛寫進去的那一筆登入</summary>
    /// <param name="code">那一筆的編號</param>
    public List<vw_access> QueryTicket(string code) =>
        [.. ValidRows.Where(row => row.type == "ticket" && row.code == code)];

    /// <summary>單一：信箱對到、還沒停用或刪除的那一位（AD）</summary>
    /// <param name="email">輸入的信箱（去頭尾空白、小寫）</param>
    public List<vw_access> QueryAccount(string email) =>
        [.. ValidRows.Where(row => row.type == "account" && row.email == email)];

    /// <summary>列表：黑名單上還擋著的這個信箱、這個信箱的網域、這個帳號；都不在是零筆</summary>
    /// <param name="email">輸入的信箱（去頭尾空白、小寫）</param>
    /// <param name="domain">信箱的網域</param>
    /// <param name="employeeNo">信箱對到的那一位的 AD；對不到是空的</param>
    public List<vw_block> QueryBlockList(string email, string domain, string? employeeNo) =>
        [.. events.vw_blocks.Where(row => (row.type == "target" && row.value == email) || (row.type == "email_domain" && row.value == domain) || (row.type == "account" && row.value == employeeNo))];

    /// <summary>密碼對不對：交給資料庫的 access_key.password_matches 用存著的 bcrypt 印鑑樣本比；信箱對不到人、還沒有密碼都是不對</summary>
    /// <param name="email">輸入的信箱</param>
    /// <param name="password">輸入的密碼</param>
    public bool QueryPasswordMatches(string email, string password) =>
        db.Database.SqlQuery<bool>($"SELECT access_key.password_matches({email}, {password}) AS \"Value\"").AsEnumerable().First();

    /// <summary>單一：權杖對到、還沒用過、沒過期的那一條設定連結</summary>
    /// <param name="code">連結上的權杖</param>
    public List<vw_access> QuerySetup(string code) =>
        [.. ValidRows.Where(row => row.type == "setup" && row.code == code && row.active == true)];

    /// <summary>已經有人員了嗎：有一位就不再開放第一次使用</summary>
    public bool QueryStarted() =>
        ValidRows.Any(row => row.type == "account");

    /// <summary>列表：通知信上的權杖對到的每一列，與按過的那一列 logout_all</summary>
    /// <param name="token">信上的權杖</param>
    public List<vw_access> QueryNotice(string token) =>
        [.. ValidRows.Where(row => token.Length > 0 && (row.notice_token == token || (row.type == "logout_all" && row.code == token)))];

    /// <summary>Have I Been Pwned：這個密碼在外洩資料裡出現過幾次；只送 SHA-1 的前 5 碼，回來的清單在這裡比對後 35 碼</summary>
    /// <param name="password">輸入的密碼</param>
    /// <param name="cancellationToken">取消</param>
    public async Task<int> QueryLeaked(string password, CancellationToken cancellationToken)
    {
        var hash = Convert.ToHexString(SHA1.HashData(Encoding.UTF8.GetBytes(password)));
        using var request = new HttpRequestMessage(HttpMethod.Get, $"https://api.pwnedpasswords.com/range/{hash[..5]}");
        request.Headers.Add("Add-Padding", "true");
        using var response = await client.SendAsync(request, cancellationToken);
        response.EnsureSuccessStatusCode();

        return (await response.Content.ReadAsStringAsync(cancellationToken))
            .Split('\n')
            .Select(line => line.Trim().Split(':'))
            .Where(part => part.Length == 2 && part[0] == hash[5..])
            .Select(part => int.Parse(part[1]))
            .DefaultIfEmpty(0)
            .First();
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>access_key 新增事件列（登入、核准、撤銷、登出所有裝置）；只新增不改</summary>
    /// <param name="rows">要新增的每一列</param>
    public void InsertAccessKeyList(IReadOnlyList<access_key> rows)
    {
        db.access_keys.AddRange(rows);
        db.SaveChanges();
    }

    /// <summary>第一次使用：交給 person 庫的 principal.start 建最上層組織、管理員角色、第一位人員；回傳他的 AD，已經有人員時回空的</summary>
    public string InsertStart(string company, string domain, string name, string email, string password)
    {
        try
        {
            return person.Database.SqlQuery<string>($"SELECT principal.start({company}, {domain}, {name}, {email}, {password}) AS \"Value\"").AsEnumerable().First();
        }
        catch (Npgsql.PostgresException error) when (error.SqlState == Npgsql.PostgresErrorCodes.UniqueViolation)
        {
            return string.Empty;
        }
    }

    /// <summary>本人用設定連結設密碼：交給 person 庫的 principal.set_password，回傳他的公司信箱；連結不能用時資料庫擋下</summary>
    /// <param name="code">連結上的權杖</param>
    /// <param name="password">本人打的密碼</param>
    public string InsertPassword(string code, string password) =>
        person.Database.SqlQuery<string>($"SELECT principal.set_password({code}, {password}) AS \"Value\"").AsEnumerable().First();

    /// <summary>發一組加入碼給一個人：交給 access 庫的 issue_join_code，回傳加入碼本身</summary>
    public string InsertJoinCode(string ownerNo, DateTime expires) =>
        db.Database.SqlQuery<string>($"SELECT access_key.issue_join_code({ownerNo}, {expires}::timestamptz) AS \"Value\"").AsEnumerable().First();

    #endregion

    #region 模型


    #endregion
}
