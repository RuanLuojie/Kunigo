using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>我的裝置傳遞：把外框和控制器收到的值交給我的裝置邏輯，結果交回</summary>
public class DevicesService(DevicesLogic logic)
{
    /// <summary>我的裝置清單：讓外框畫出登入著和等核准的裝置</summary>
    public List<vw_access_key> LoadDevices(string focus) =>
        logic.Devices(focus);

    /// <summary>核准新裝置：讓新裝置加入</summary>
    public PageData.Answer LoadApproved(string employeeNo, string ticket, string code, short number) =>
        logic.Approve(employeeNo, ticket, code, number);

    /// <summary>撤銷裝置：撤銷一台或拒絕等核准的那一台</summary>
    public PageData.Answer LoadRevoked(string employeeNo, string code) =>
        logic.Revoke(employeeNo, code);

    /// <summary>還有人在用：讓這台裝置的閒置時間重新算</summary>
    public void LoadStayed() =>
        logic.Stay();
}
