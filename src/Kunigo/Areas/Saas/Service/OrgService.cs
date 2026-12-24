using Models.Shared;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Service;

/// <summary>組織與人員的傳遞：控制器收到的值交給 Logic，結果原樣交回</summary>
public class OrgService(OrgLogic logic)
{
    /// <summary>可以選的主體：下拉選單要列的部門、角色、人員</summary>
    public List<vw_principal> LoadChoices() =>
        logic.Choices();

    /// <summary>可以選的功能：角色表單要列的目錄、畫面和按鈕</summary>
    public List<vw_asset_registry> LoadAssets() =>
        logic.Assets();

    /// <summary>組織一頁：查詢區條件和排序對得上的那一頁</summary>
    public PageQuery.Found<vw_principal> LoadSheet(PageData.Find find) =>
        logic.List(find);

    /// <summary>組織紀錄：這一頁的一頁紀錄</summary>
    public PageQuery.Found<vw_event_log> LoadLog(string kind, vw_event_log find, int skip, int take) =>
        logic.Log(kind, find, skip, take);

    /// <summary>儲存：新增、修改，或一次改很多筆</summary>
    public PageData.Answer LoadSaved(string kind, IReadOnlyList<vw_principal> rows, IReadOnlyList<vw_principal> was) =>
        logic.Save(kind, rows, was);

    /// <summary>儲存並辦好：新增一位人員，一次辦好</summary>
    public PageData.Answer LoadHired(string kind, IReadOnlyList<vw_principal> rows) =>
        logic.SaveReady(kind, rows);

    /// <summary>辦好：把建立好的人員辦好</summary>
    public PageData.Answer LoadReady(string kind, int id) =>
        logic.Ready(kind, id);

    /// <summary>發設定連結：替辦好的人員再發一條</summary>
    public PageData.Answer LoadJoined(string kind, int id) =>
        logic.Join(kind, id);

    /// <summary>更換密碼：舊密碼失效、發設定連結</summary>
    public PageData.Answer LoadRenewed(string kind, int id) =>
        logic.Password(kind, id);

    /// <summary>停用的種類：停用、刪除這類按鈕</summary>
    public List<vw_principal> LoadStops() =>
        logic.Stops();

    /// <summary>停用、刪除：照選的那一種停用一筆</summary>
    public PageData.Answer LoadStopped(string kind, int id, string? stop, string? name) =>
        logic.Stop(kind, id, stop, name);

    /// <summary>復原：收回剛才的停用、刪除</summary>
    public PageData.Answer LoadRestored(string kind, int id) =>
        logic.Restore(kind, id);
}
