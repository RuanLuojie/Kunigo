using Microsoft.AspNetCore.Mvc;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Core;

/// <summary>Saas 區域每一支控制器的底</summary>
/// <remarks>區域掛在這裡，各控制器不重抄；登入與授權由 Security/ 處理，這裡只讀登入那一位是誰。</remarks>
[Area("Saas")]
public abstract class BaseController : Controller
{
    /// <summary>登入的帳號編號</summary>
    protected int AccountId => User.AccountId();

    /// <summary>登入那一位的公司信箱</summary>
    protected string Mailbox => User.Email();

    /// <summary>登入那一位的 AD</summary>
    protected string EmployeeNo => string.Concat(User.EmployeeNo());
}
