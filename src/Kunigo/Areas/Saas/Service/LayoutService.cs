using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>外框：把入口收到的值換成 Logic 要的形狀交給 Logic，結果原樣交回</summary>
public class LayoutService(LayoutLogic logic)
{
    /// <summary>功能選單：左邊功能選單要的</summary>
    public List<vw_asset_registry> LoadMenu() =>
        logic.Menu();

    /// <summary>帳號列：右上角帳號要的</summary>
    public List<vw_principal> LoadPeople() =>
        logic.People();

    /// <summary>復原的時限：刪掉、停用之後幾秒內按得到「復原」</summary>
    public int LoadUndo() =>
        logic.Undo();

    /// <summary>閒置登出時間：公司資料設定的分鐘數</summary>
    public int LoadIdle() =>
        logic.Idle();
}
