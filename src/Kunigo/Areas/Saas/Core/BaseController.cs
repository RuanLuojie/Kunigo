using Microsoft.AspNetCore.Mvc;
using Kunigo.Security.Ticket;

namespace Kunigo.Areas.Saas.Core;

/// <summary>Saas 控制器的底：每一支 Saas 控制器都拿得到登入那一位的帳號編號、信箱、AD</summary>
[Area("Saas")]
[AnswerFilter]
public abstract class BaseController : Controller
{
    /// <summary>帳號編號：登入那一位的帳號編號，沒登入是 0</summary>
    protected int AccountId => User.AccountId();

    /// <summary>公司信箱：登入那一位的公司信箱</summary>
    protected string Mailbox => User.Email();

    /// <summary>AD：登入那一位的 AD，紀錄寫是誰做的</summary>
    protected string EmployeeNo => string.Concat(User.EmployeeNo());
}
