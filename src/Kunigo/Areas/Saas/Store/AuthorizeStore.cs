using System.Net;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Store;

/// <summary>登入資料庫函式：比對密碼、設密碼、建立公司交給資料庫做</summary>
public class AuthorizeStore(SharedDbContext shared)
{
    #region 專用查詢方法

    /// <summary>比對密碼：確認人員打的密碼和存著的一樣</summary>
    public bool QueryPasswordMatches(string email, string password) =>
        shared.Database.SqlQuery<bool>($"SELECT principal.password_matches({email}, {password}) AS \"Value\"").AsEnumerable().First();

    /// <summary>密碼哪裡要改：看兩格密碼合不合規則</summary>
    public List<PageData.Fault> QueryPasswordFaults(string? password, string? again) =>
        [.. shared.Database.SqlQuery<PageData.Fault>($"SELECT field, message FROM principal.password_faults({password}, {again})")];

    /// <summary>第一次使用哪裡要改：看第一位管理員填的每一格合不合規則</summary>
    public List<PageData.Fault> QueryStartFaults(brand company, principal person, string? password, string? again) =>
        [.. shared.Database.SqlQuery<PageData.Fault>($"SELECT field, message FROM principal.start_faults({company.name}, {company.domain}, {person.name}, {person.email}, {password}, {again}, {company.site})")];

    #endregion

    #region 資料庫函式

    /// <summary>設密碼：讓資料庫一次換好密碼、記下登入、核准這台裝置</summary>
    public void InsertSetUp(string code, string password, access_key login) =>
        shared.Database.ExecuteSql($"SELECT principal.set_up({code}, {password}, {Row(login)}::jsonb)");

    /// <summary>建立公司：讓資料庫一次建好公司、第一位人員、公司資料，記下登入並核准這台裝置</summary>
    public void InsertStartUp(string code, brand company, principal person, string password, access_key login) =>
        shared.Database.ExecuteSql($"SELECT principal.start_up({code}, {company.name}, {company.domain}, {person.name}, {person.email}, {password}, {company.site}, {Row(login)}::jsonb)");

    #endregion

    #region 形狀

    /// <summary>登入資料：把一筆登入寫成資料庫函式收的格式</summary>
    private string Row(access_key login) =>
        JsonSerializer.Serialize(shared.Entry(login).Properties.ToDictionary(one => one.Metadata.GetColumnName(), one => one.CurrentValue switch
        {
            byte[] hash => $"\\x{Convert.ToHexStringLower(hash)}",
            IPAddress address => address.ToString(),
            var value => value,
        }));

    #endregion
}
