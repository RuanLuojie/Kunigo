using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.Json.Nodes;
using Microsoft.EntityFrameworkCore;
using Models.Mail;
using EdgeDb = Models.Edge;

namespace Kunigo.Areas.Saas.Store;

/// <summary>監控台的設定唯一碰資料庫和外部服務的型別</summary>
/// <remarks>寄件服務在 mail 庫、Cloudflare 在 edge 庫，讀各自的 vw_、寫各自的表；
/// 下拉選單的選項拿權杖去問 Cloudflare。看得到哪幾列由資料庫的 Row-Level Security 決定。</remarks>
public class SettingsStore(MailDbContext mail, EdgeDb.EdgeDbContext edge, HttpClient client)
{
    /// <summary>Cloudflare 的 API 網址：connection 那一列的 url 空的時用這個</summary>
    public const string CloudflareApi = "https://api.cloudflare.com/client/v4";

    /// <summary>呼叫外部服務最多等幾秒：超過就當讀不到</summary>
    private static readonly TimeSpan Timeout = TimeSpan.FromSeconds(15);

    #region 專用查詢方法

    /// <summary>列表：每一個寄件服務，照試的順序</summary>
    public List<vw_sender> QuerySenders() =>
        [.. mail.vw_senders];

    /// <summary>列表：edge 庫的每一列連線資訊（Cloudflare）</summary>
    public List<EdgeDb.vw_connection> QueryEdgeConnections() =>
        [.. edge.vw_connections];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>sender 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertSenderList(IReadOnlyList<sender> rows)
    {
        foreach (var row in rows)
        {
            Write(mail, row, row.id);
        }

        mail.SaveChanges();
    }

    /// <summary>sender 的刪除：把這幾列刪掉</summary>
    /// <param name="ids">要刪的編號</param>
    public void DeleteSenderList(IReadOnlyList<int> ids) =>
        mail.senders.Where(row => ids.Contains(row.id)).ExecuteDelete();

    /// <summary>edge 庫 connection 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertEdgeConnectionList(IReadOnlyList<EdgeDb.connection> rows)
    {
        foreach (var row in rows)
        {
            Write(edge, row, row.id);
        }

        edge.SaveChanges();
    }

    /// <summary>一列交給 EF：編號是 0 的新增；有編號的整列標成改過，created_at 維持原值</summary>
    /// <param name="db">那一列所在的庫</param>
    /// <param name="row">那一列</param>
    /// <param name="id">那一列的編號</param>
    private static void Write(DbContext db, object row, int id)
    {
        var entry = db.Entry(row);
        entry.State = new[] { EntityState.Added, EntityState.Modified }[Convert.ToInt32(id > 0)];
        new[] { entry.Property("created_at") }.Where(_ => id > 0).ToList().ForEach(one => one.IsModified = false);
    }

    #endregion

    #region 外部服務

    /// <summary>用權杖問 Cloudflare 一個網址，回覆原樣交回；連不上、逾時、權杖不對回空的</summary>
    /// <param name="api">API 網址</param>
    /// <param name="token">API 權杖</param>
    /// <param name="path">接在 API 網址後面的路徑</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<JsonNode?> QueryCloudflare(string api, string token, string path, CancellationToken cancellationToken) =>
        Get(string.Concat(api.TrimEnd('/'), path), token, cancellationToken);

    /// <summary>帶著權杖送一個 GET；回 2xx 才交回內容，其餘（連不上、逾時、權杖不對、不是 JSON）回空的</summary>
    /// <param name="url">網址</param>
    /// <param name="token">放在 Authorization: Bearer 的權杖</param>
    /// <param name="cancellationToken">請求取消</param>
    private async Task<JsonNode?> Get(string url, string token, CancellationToken cancellationToken)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
        timeout.CancelAfter(Timeout);

        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, url);
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
            using var response = await client.SendAsync(request, timeout.Token);
            var text = await response.Content.ReadAsStringAsync(timeout.Token);

            return new[] { text }.Where(_ => response.IsSuccessStatusCode).Select(one => JsonNode.Parse(one)).FirstOrDefault();
        }
        catch (Exception error) when (error is HttpRequestException or JsonException or InvalidOperationException or FormatException
                                      || error is OperationCanceledException && !cancellationToken.IsCancellationRequested)
        {
            return null;
        }
    }

    #endregion
}
