using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>組織與人員的傳遞：控制器收到的值交給 Logic，結果原樣交回</summary>
/// <remarks>只傳資料：不決定要查什麼、寫什麼，那些在 Logic；不碰資料庫也不碰 HttpContext。</remarks>
public class OrgService(OrgLogic logic)
{
    /// <summary>下拉選單要列的部門、角色、人員、功能</summary>
    /// <param name="accountId">登入的人的編號</param>
    public OrgLogic.Options LoadOptions(int accountId) =>
        logic.Open(accountId);

    /// <summary>一頁資料</summary>
    /// <param name="find">哪一頁、條件、排序、從第幾筆拿幾筆</param>
    public OrgLogic.Sheet LoadSheet(OrgLogic.Find find) =>
        logic.List(find);

    /// <summary>一頁紀錄</summary>
    /// <param name="find">哪一頁、哪一筆、操作的人、名稱、從第幾筆拿幾筆</param>
    public OrgLogic.LogSheet LoadLog(OrgLogic.LogFind find) =>
        logic.Log(find);

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    /// <param name="input">哪一頁、要寫的每一筆</param>
    public OrgLogic.Answer LoadSaved(OrgLogic.SaveInput input) =>
        logic.Save(input);

    /// <summary>對一筆做一件事：辦好、發設定連結、更換密碼、停用、刪除、復原</summary>
    /// <param name="input">哪一頁、哪一筆、做什麼</param>
    public OrgLogic.Answer LoadActed(OrgLogic.ActInput input) =>
        logic.Act(input);
}
