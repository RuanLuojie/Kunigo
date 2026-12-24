using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using Kunigo.Areas.Saas.Logic;
using Kunigo.Extensions;

namespace Kunigo.Areas.Saas.Core;

/// <summary>沒做成的回覆：送來的字太長、資料庫擋下的，都用同一種回覆把原因交給畫面</summary>
public sealed class AnswerFilterAttribute : ActionFilterAttribute, IExceptionFilter
{
    /// <summary>限制的說明：資料庫的限制擋下來時給使用者看的字</summary>
    private static readonly Dictionary<string, string> Checks = new()
    {
        ["asset_registry_code_key"] = "這個權限 ID 已經有別的項目用了",
        ["asset_registry_page_url_key"] = "這個網址已經有別的畫面用了",
        ["principal_email"] = "這個公司信箱已經有人用了",
        ["vault_entry_one_key"] = "已經有保險箱了",
        ["mail_signature"] = "簽名已經被改過，重新打開設定再存一次",
    };

    /// <summary>動作做之前：送來的值不對就不做，回每一個原因</summary>
    public override void OnActionExecuting(ActionExecutingContext context)
    {
        if (HttpMethods.IsPost(context.HttpContext.Request.Method) && !context.ModelState.IsValid)
        {
            var faults = context.ModelState.SelectMany(one => one.Value!.Errors.Select(error => new PageData.Fault { field = one.Key.Split('.')[^1], message = error.ErrorMessage })).ToList();
            context.Result = new JsonResult(new PageData.Answer { kind = "error", message = string.Join("；", faults.Select(one => one.message).Distinct()), faults = faults });
        }
    }

    /// <summary>回覆之前：做成或失敗、為什麼，寫進這一次請求的紀錄</summary>
    public override void OnResultExecuting(ResultExecutingContext context) =>
        Note(context.HttpContext, (context.Result as JsonResult)?.Value ?? (context.Result as ObjectResult)?.Value);

    /// <summary>資料庫擋下：把擋下的原因回給畫面，其他的錯照常往外丟</summary>
    public void OnException(ExceptionContext context)
    {
        var refused = context.Exception as PostgresException ?? (context.Exception as DbUpdateException)?.InnerException as PostgresException;
        var reason = refused?.SqlState switch
        {
            null => context.Exception is DbUpdateConcurrencyException ? PageData.Answer.Gone().message : null,
            PostgresErrorCodes.RaiseException => refused.MessageText,
            PostgresErrorCodes.StringDataRightTruncation => $"送來的字太長，最多 {string.Concat(refused.MessageText.Where(char.IsAsciiDigit))} 個字",
            PostgresErrorCodes.InvalidTextRepresentation => "送來的內容讀不出來",
            _ => Checks.GetValueOrDefault(string.Concat(refused.ConstraintName)),
        };

        if (reason != null)
        {
            context.Result = new JsonResult(PageData.Answer.Error(reason));
            Note(context.HttpContext, PageData.Answer.Error(reason));
            context.ExceptionHandled = true;
        }
    }

    /// <summary>記下結果：回覆寫的是做成還是失敗，失敗的連同那句話</summary>
    private static void Note(HttpContext context, object? value)
    {
        if (value is PageData.Answer answer)
        {
            context.Visit().result = answer.kind == "error" ? "failed" : "ok";
            context.Visit().reason = answer.kind == "error" ? answer.message : null;
        }
    }
}
