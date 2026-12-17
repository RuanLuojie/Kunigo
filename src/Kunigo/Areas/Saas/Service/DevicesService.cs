using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>我的裝置的傳遞：控制器收到的值交給 Logic，結果原樣交回</summary>
/// <remarks>只傳資料：不決定要查什麼、寫什麼，那些在 Logic；不碰資料庫也不碰 HttpContext。</remarks>
public class DevicesService(DevicesLogic logic)
{
    /// <summary>外框的我的裝置</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="focus">網址指到的那一台</param>
    public DevicesLogic.DeviceList LoadDevices(string employeeNo, string focus) =>
        logic.Devices(employeeNo, focus);

    /// <summary>核准新裝置</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="ticket">這一次拿著的票的編號</param>
    /// <param name="code">要核准的那一台</param>
    /// <param name="number">選的數字</param>
    public void LoadApproved(string employeeNo, string ticket, string code, short number) =>
        logic.Approve(employeeNo, ticket, code, number);

    /// <summary>撤銷一台，或拒絕等核准的那一台</summary>
    /// <param name="employeeNo">登入那一位的 AD</param>
    /// <param name="code">那一台</param>
    public void LoadRevoked(string employeeNo, string code) =>
        logic.Revoke(employeeNo, code);
}
