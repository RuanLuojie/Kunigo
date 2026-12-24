using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Kunigo.Areas.Saas.Core;
using Kunigo.Areas.Saas.Service;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Controllers;

/// <summary>我的裝置：讓人員核准自己的新裝置、撤銷一台</summary>
public class DevicesController(DevicesService sev) : BaseController
{
    /// <summary>核准新裝置：讓人員選出新裝置上的數字，讓它加入</summary>
    [HttpPost]
    public IActionResult Approve([StringLength(64)] string? code, short number) =>
        Json(sev.LoadApproved(EmployeeNo, User.Ticket(), string.Concat(code), number));

    /// <summary>撤銷裝置：讓人員撤銷一台，或拒絕等核准的那一台</summary>
    [HttpPost]
    public IActionResult Revoke([StringLength(64)] string? code) =>
        Json(sev.LoadRevoked(EmployeeNo, string.Concat(code)));

    /// <summary>更新閒置時間：人員在這台裝置按、打字時，讓閒置時間重新算</summary>
    [HttpPost]
    public IActionResult Stay()
    {
        sev.LoadStayed();

        return NoContent();
    }
}
