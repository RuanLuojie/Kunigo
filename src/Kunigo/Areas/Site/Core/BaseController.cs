using Microsoft.AspNetCore.Mvc;

namespace Kunigo.Areas.Site.Core;

/// <summary>Site 區域每一支控制器的底：屬於整個站台、不屬於任何一個區域的頁（例：錯誤頁）</summary>
[Area("Site")]
public abstract class BaseController : Controller
{
}
