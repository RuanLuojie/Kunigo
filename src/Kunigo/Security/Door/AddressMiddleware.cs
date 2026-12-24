using Microsoft.AspNetCore.StaticAssets;

namespace Kunigo.Security.Door;

/// <summary>站台網址：從別的網址打開的，轉到寫著站台網址的那一頁</summary>
public class AddressMiddleware(RequestDelegate next)
{
    /// <summary>站台網址頁：寫著這個站台的網址是哪一個</summary>
    public const string Page = "/address";

    /// <summary>檢查網域：改站台網址的人、登入的管理員的瀏覽器走一遍的那個路徑</summary>
    public const string Walk = "/door";

    /// <summary>轉過去：打得開的、哪一個網址都打得開的照常往下走</summary>
    public Task InvokeAsync(HttpContext context)
    {
        var free = context.GetEndpoint()?.Metadata;

        return context.Features.Get<DoorLogic.Address>()!.opens || free?.GetMetadata<AnyAddressAttribute>() is not null || free?.GetMetadata<StaticAssetDescriptor>() is not null
            ? next(context)
            : Results.Redirect(Page).ExecuteAsync(context);
    }
}

/// <summary>哪一個網址都打得開：站台網址頁和它要的圖、檢查網域</summary>
[AttributeUsage(AttributeTargets.Class | AttributeTargets.Method)]
public sealed class AnyAddressAttribute : Attribute;
