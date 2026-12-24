using Microsoft.AspNetCore.Mvc;

namespace Kunigo.Areas.Site.Core;

/// <summary>站台控制器底：屬於整個站台、不屬於任何區域的頁共用</summary>
[Area("Site")]
public abstract class BaseController : Controller
{
}
