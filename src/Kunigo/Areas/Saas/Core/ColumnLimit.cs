using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.ModelBinding.Metadata;
using Microsoft.EntityFrameworkCore;

namespace Kunigo.Areas.Saas.Core;

/// <summary>欄位的上限：送來的字太長、數字太大時，照資料表那一欄的定義擋下，寫最多多少</summary>
public sealed class ColumnLimit : IValidationMetadataProvider
{
    /// <summary>補上檢查和原因：讓每一個有上限的欄位都有給使用者看的字</summary>
    public void CreateValidationMetadata(ValidationMetadataProviderContext context)
    {
        var checks = context.ValidationMetadata.ValidatorMetadata;
        checks.OfType<StringLengthAttribute>().Where(one => one.ErrorMessage == null).ToList()
            .ForEach(one => one.ErrorMessage = "送來的字太長，最多 {1} 個字");

        foreach (var most in context.Attributes.OfType<PrecisionAttribute>().Select(one => Math.Pow(10, one.Precision - (one.Scale ?? 0)) - 1))
        {
            checks.Add(new RangeAttribute(-most, most) { ErrorMessage = "送來的數字太大，最多 {2}" });
        }
    }
}
