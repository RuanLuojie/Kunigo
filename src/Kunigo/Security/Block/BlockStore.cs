using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Options;
using System.Text.Json;
using Models.Event;
using Kunigo.Security.Audit;

namespace Kunigo.Security.Block;

/// <summary>封鎖名單資料存取：vw_block，與偵測規則的請求內容比對（detection_rule.match_request，這次請求的每一項）</summary>
public class BlockStore(EventDbContext db, IMemoryCache cache, IOptions<BlockStore.BlockSetting> setting)
{
    /// <summary>名單快取的代號：寫名單的丟掉它，下一個請求重新讀</summary>
    public const string CacheKey = "vw_block";

    #region 統一的查詢來源

    /// <summary>封鎖中的對象</summary>
    private IQueryable<vw_block> ValidBlocks => db.vw_blocks;

    #endregion

    #region 專用查詢方法

    /// <summary>封鎖中的對象</summary>
    /// <remarks>整份名單快取 Security:BlockedIpCacheSeconds 秒。</remarks>
    public List<vw_block> QueryBlockList() =>
        cache.GetOrCreate(CacheKey, entry =>
        {
            entry.AbsoluteExpirationRelativeToNow = TimeSpan.FromSeconds(setting.Value.BlockedIpCacheSeconds);

            return ValidBlocks.ToList();
        })!;

    /// <summary>列表：這個請求的內容中了、要擋的偵測規則名稱；沒中是零筆</summary>
    /// <param name="visit">這次請求送來的每一項（照欄名寫成 JSON 交給資料庫）</param>
    public List<string> QueryMatchList(AuditLogic.Visit visit) =>
        [.. db.Database.SqlQuery<string>($"SELECT title AS \"Value\" FROM detection_rule.match_request({JsonSerializer.Serialize(visit)}::jsonb)")];

    #endregion

    #region 模型

    /// <summary>封鎖名單快取設定（Security，啟動時讀一次）</summary>
    public class BlockSetting
    {
        /// <summary>名單快取秒數</summary>
        public int BlockedIpCacheSeconds { get; set; }
    }

    #endregion
}
