using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>支援：有問題時找誰、Kunigo 的原始碼在哪裡</summary>
public class SupportLogic(BrandStore brands)
{
    /// <summary>Kunigo 原始碼的網址</summary>
    public const string Source = "https://github.com/RuanLuojie/Kunigo";

    /// <summary>打開支援頁：公司資料；沒設過的欄位是「—」</summary>
    public Page Open()
    {
        var brand = brands.QueryBrand();
        return new Page
        {
            name = string.Concat(brand?.name),
            support_email = string.Concat(brand?.support_email),
            site = string.Concat(brand?.site),
        };
    }

    #region 模型

    /// <summary>支援頁要的</summary>
    public class Page
    {
        /// <summary>公司名稱</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>客服信箱</summary>
        public string support_email { get; set; } = string.Empty;

        /// <summary>站台網址</summary>
        public string site { get; set; } = string.Empty;

        /// <summary>Kunigo 原始碼的網址</summary>
        public string source { get; set; } = Source;
    }

    #endregion
}
