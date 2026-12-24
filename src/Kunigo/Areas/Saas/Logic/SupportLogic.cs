using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>支援邏輯：讓人員知道有問題時找誰</summary>
public class SupportLogic(BrandStore brands)
{
    /// <summary>原始碼網址：Kunigo 原始碼放在哪裡</summary>
    public const string Source = "https://github.com/RuanLuojie/Kunigo";

    /// <summary>支援頁：讓人員看到公司資料</summary>
    public vw_brand Open() =>
        brands.QueryBrandItem()!;
}
