using System.Text.Json.Serialization.Metadata;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Microsoft.AspNetCore.Mvc.ModelBinding.Binders;
using Microsoft.AspNetCore.Mvc.ModelBinding.Metadata;
using Microsoft.Extensions.Options;

namespace Kunigo.Areas.Saas.Core;

/// <summary>只收列出來的欄：入口收資料庫的型別時，一定要用 [Bind] 列出這份表單有的欄；一次收好幾列時每一列都照它擋</summary>
public sealed class ListedFields : IModelBinderProvider
{
    /// <summary>怎麼收：入口的參數是資料庫的型別（一列或好幾列）才由這裡決定</summary>
    public IModelBinder? GetBinder(ModelBinderProviderContext context)
    {
        if (context.Metadata.MetadataKind == ModelMetadataKind.Property && context.Metadata.ContainerType!.Namespace?.StartsWith("Models.", StringComparison.Ordinal) == true && context.Metadata.ModelType.IsValueType && !context.Metadata.IsNullableValueType)
        {
            return new Blank(new SimpleTypeModelBinder(context.Metadata.ModelType, context.Services.GetRequiredService<ILoggerFactory>()));
        }

        var row = context.Metadata.ElementType ?? context.Metadata.ModelType;
        if (context.Metadata.MetadataKind != ModelMetadataKind.Parameter || row.Namespace?.StartsWith("Models.", StringComparison.Ordinal) != true)
        {
            return null;
        }

        var listed = (context.BindingInfo.PropertyFilterProvider ?? throw new InvalidOperationException($"{context.Metadata.Name} 要用 [Bind] 列出這份表單有的欄")).PropertyFilter;

        return context.Metadata.ElementMetadata == null ? null : (IModelBinder)Activator.CreateInstance(
            typeof(CollectionModelBinder<>).MakeGenericType(row),
            new Row(context.CreateBinder(context.Metadata.ElementMetadata), listed),
            context.Services.GetRequiredService<ILoggerFactory>(),
            true,
            context.Services.GetRequiredService<IOptions<MvcOptions>>().Value)!;
    }

    /// <summary>送到畫面的列：資料庫的型別只送有值的欄</summary>
    public static void Filled(JsonTypeInfo info) =>
        info.Properties.Where(_ => info.Type.Namespace?.StartsWith("Models.", StringComparison.Ordinal) == true).ToList()
            .ForEach(one => one.ShouldSerialize = (_, value) => value != null);

    /// <summary>沒填的數字、編號：空的格子跟沒送來一樣，能不能空由資料庫決定</summary>
    private sealed class Blank(IModelBinder inner) : IModelBinder
    {
        /// <summary>收一格：有填的才收</summary>
        public Task BindModelAsync(ModelBindingContext bindingContext) =>
            string.IsNullOrWhiteSpace(bindingContext.ValueProvider.GetValue(bindingContext.ModelName).FirstValue) ? Task.CompletedTask : inner.BindModelAsync(bindingContext);
    }

    /// <summary>一列：照 [Bind] 列出的欄收</summary>
    private sealed class Row(IModelBinder inner, Func<ModelMetadata, bool> listed) : IModelBinder
    {
        /// <summary>收一列：沒列出來的欄不收</summary>
        public Task BindModelAsync(ModelBindingContext bindingContext)
        {
            bindingContext.PropertyFilter = listed;

            return inner.BindModelAsync(bindingContext);
        }
    }
}

/// <summary>清空的格子：公版表格送回來的是 vw_ 的一列，清空的格子是空字串，沒送的才是沒有值</summary>
public sealed class ClearedText : IDisplayMetadataProvider
{
    /// <summary>空字串照收：只管 vw_ 的型別</summary>
    public void CreateDisplayMetadata(DisplayMetadataProviderContext context)
    {
        if (context.Key.ContainerType?.Name.StartsWith("vw_", StringComparison.Ordinal) == true)
        {
            context.DisplayMetadata.ConvertEmptyStringToNull = false;
        }
    }
}
