using Models.Shared;
using Kunigo.Areas.Saas.Store;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>登入邏輯：讓人員登入、設密碼、建立公司，並記下每一次登入</summary>
public class AuthorizeLogic(AuthorizeStore store, AccessStore access)
{
    #region 登入頁

    /// <summary>登入頁狀態：讓登入頁知道這台瀏覽器該看登入、等核准、第一台裝置還是被拒</summary>
    public vw_access_key Gate() =>
        access.QueryItems("gate", null).First();

    /// <summary>登入：記下這次登入，過了讓人員拿到票，沒過告訴他原因</summary>
    public vw_access_key Login(string? email, string? password, access_key login)
    {
        login.email = string.Concat(email).Trim();

        if (!store.QueryPasswordMatches(login.email, string.Concat(password)))
        {
            login.revoked_by = "wrong";
        }

        access.InsertAccessKeyList([login]);

        return access.QueryItem("ticket", login.code).First();
    }

    /// <summary>登出：結束這台瀏覽器拿著的票</summary>
    public void Logout()
    {
        access.InsertAccessKeyList([.. access.QueryItems("held", null).Select(row => new access_key { type = "revoke", owner_no = row.employee_no, target_code = row.code, revoked_by = "logout" })]);
    }

    #endregion

    #region 連結

    /// <summary>連結：讓打開設定密碼、第一次使用、「不是我」連結的人看到連結能不能用</summary>
    public vw_access_key? Link(string type, string? code) =>
        access.QueryItem(type, string.Concat(code)).FirstOrDefault();

    /// <summary>設定密碼：讓人員設好密碼，這台裝置同時登入、加入；沒設成時交回哪一格要改</summary>
    public List<PageData.Fault> SetUp(string? code, string? password, string? again, access_key login)
    {
        if (Link("setup", code)?.active != true)
        {
            return [new() { field = "code", message = "這條連結不能用了" }];
        }

        var faults = store.QueryPasswordFaults(password, again);

        if (faults.Count == 0)
        {
            store.InsertSetUp(code!, password!, login);
        }

        return faults;
    }

    /// <summary>建立公司：讓第一位管理員建好公司和自己的帳號，這台裝置直接加入；沒建成時交回哪一格要改</summary>
    public List<PageData.Fault> Start(string? code, brand company, principal person, string? password, string? again, access_key login)
    {
        if (Link("start", code)?.active != true)
        {
            return [new() { field = "code", message = "要用裝 Kunigo 時印出來的網址打開" }];
        }

        var faults = store.QueryStartFaults(company, person, password, again);

        if (faults.Count == 0)
        {
            store.InsertStartUp(code!, company, person, password!, login);
        }

        return faults;
    }

    /// <summary>不是我：讓人員從安全信登出每一台裝置，或換回原本的本人信箱，照那封信的連結；同一個連結再按一次不再記一筆</summary>
    public void NotMe(string? token)
    {
        var link = Link("notice", token);

        if (link?.active == true)
        {
            access.InsertAccessKeyList([new access_key { type = link.step!, code = link.code! }]);
        }
    }

    #endregion
}
