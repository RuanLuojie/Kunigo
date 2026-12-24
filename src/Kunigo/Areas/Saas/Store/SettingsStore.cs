using System.Xml.Linq;
using Microsoft.AspNetCore.Mvc.Controllers;
using Microsoft.AspNetCore.Mvc.Infrastructure;
using Microsoft.EntityFrameworkCore;
using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Store;

/// <summary>監控台設定的資料：讀設定的卡片和防火牆，讀寫寄件服務、Cloudflare 連線、雲端機房、偵測規則，寫選了哪一份 IP 清單</summary>
public class SettingsStore(SharedDbContext shared, IActionDescriptorCollectionProvider pages)
{
    /// <summary>站台的每一支 API：編號是條件「endpoint contains」後面的字，名稱是程式說明寫的功能名稱</summary>
    private static List<SettingsLogic.Choice>? every;

    #region 專用查詢方法

    /// <summary>單一：一個寄件服務</summary>
    public vw_sender? QuerySenderItem(int id) =>
        shared.vw_senders.FirstOrDefault(row => row.id == id);

    /// <summary>列表：每一個寄件服務，照試的順序</summary>
    public List<vw_sender> QuerySenderItems() =>
        [.. shared.vw_senders];

    /// <summary>單一：一種外部服務的連線資訊（例：cloudflare）</summary>
    public vw_connection QueryConnectionItem(string type) =>
        shared.vw_connections.First(row => row.type == type);

    /// <summary>列表：設定的每一張卡片，照排好的順序</summary>
    public List<vw_service> QueryServiceItems() =>
        [.. shared.vw_services];

    /// <summary>列表：防火牆的一種列（例：work、rule），照排好的順序</summary>
    public List<vw_firewall> QueryFirewallItems(string type) =>
        [.. shared.vw_firewalls.Where(row => row.type == type).OrderBy(row => row.position).ThenBy(row => row.item_id).ThenBy(row => row.name)];

    /// <summary>列表：IP 範圍的一種列（例：cloud），照名稱</summary>
    public List<vw_ip_range> QueryRangeItems(string type) =>
        [.. shared.vw_ip_ranges.Where(row => row.type == type).OrderBy(row => row.name).ThenBy(row => row.asn)];

    /// <summary>單一：一條偵測規則</summary>
    public vw_detection_rule? QueryRuleItem(int id) =>
        shared.vw_detection_rules.FirstOrDefault(row => row.id == id);

    /// <summary>列表：寫規則時能選的每一項（資料欄位、登記過名稱的站台功能、封鎖對象、通知信範本）</summary>
    public List<SettingsLogic.Choice> QueryChoiceItems() =>
        [.. shared.Database.SqlQuery<SettingsLogic.Choice>($"SELECT kind, code, name FROM detection_rule.choices()")];

    /// <summary>列表：一條還沒存的規則，過去 24 小時符合紀錄和預計封鎖對象</summary>
    public List<SettingsLogic.Seen> QuerySeenItems(detection_rule row) =>
        [.. shared.Database.SqlQuery<SettingsLogic.Seen>($"SELECT kind, total, at_text, ip_text, who_text, api_text, value_text, people_text FROM detection_rule.preview({row.id}, {row.condition}, {row.group_by}, {row.window_seconds}, {row.max_count}, {row.blocks}, {row.notice_code})")];

    /// <summary>列表：站台的每一個功能，名稱從跟著程式出去的說明檔讀</summary>
    public List<SettingsLogic.Choice> QueryApiItems()
    {
        if (every == null)
        {
            var notes = XDocument.Load(Path.Combine(AppContext.BaseDirectory, "Kunigo.xml")).Descendants("member")
                .ToLookup(one => one.Attribute("name")!.Value[2..].Split('(')[0], one => one.Value.Trim().Split('：')[0]);
            every = [.. pages.ActionDescriptors.Items.OfType<ControllerActionDescriptor>()
                .Select(one => (type: one.ControllerTypeInfo, name: one.MethodInfo.Name))
                .Distinct()
                .Select(one => new SettingsLogic.Choice { kind = "api", code = $".{one.type.Name}.{one.name} ", name = $"{notes[one.type.FullName!].First()}：{notes[$"{one.type.FullName}.{one.name}"].First()}" })
                .OrderBy(one => one.code)];
        }

        return every;
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>sender 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換；沒送新的密碼、權杖就留著原本的）</summary>
    public void InsertSenderList(IReadOnlyList<sender> rows)
    {
        shared.senders.UpdateRange(rows);
        shared.SaveChanges();
    }

    /// <summary>sender 的刪除：把這幾列刪掉，已經沒有的不算錯</summary>
    public void DeleteSenderList(IReadOnlyList<int> ids)
    {
        shared.senders.Where(row => ids.Contains(row.id)).ExecuteDelete();
    }

    /// <summary>sender 的順序：只換這幾列的 position，其他欄不動，已經沒有的不算錯</summary>
    public void InsertSeatList(IReadOnlyList<sender> rows) =>
        rows.ToList().ForEach(row => shared.senders.Where(one => one.id == row.id).ExecuteUpdate(one => one.SetProperty(each => each.position, row.position)));

    /// <summary>connection 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    public void InsertConnectionList(IReadOnlyList<connection> rows)
    {
        shared.connections.UpdateRange(rows);
        shared.SaveChanges();
    }

    /// <summary>ip_range 的寫入：把這幾列加進去</summary>
    public void InsertRangeList(IReadOnlyList<ip_range> rows)
    {
        shared.ip_ranges.AddRange(rows);
        shared.SaveChanges();
    }

    /// <summary>ip_range 的刪除：把這幾列刪掉</summary>
    public void DeleteRangeList(IReadOnlyList<long> ids)
    {
        shared.ip_ranges.Where(row => ids.Contains(row.id)).ExecuteDelete();
    }

    /// <summary>detection_rule 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    public void InsertRuleList(IReadOnlyList<detection_rule> rows)
    {
        shared.detection_rules.UpdateRange(rows);
        shared.SaveChanges();
    }

    /// <summary>detection_rule 的刪除：把這幾列刪掉</summary>
    public void DeleteRuleList(IReadOnlyList<int> ids)
    {
        ids.ToList().ForEach(id => shared.Entry(new detection_rule { id = id }).State = EntityState.Deleted);
        shared.SaveChanges();
    }

    /// <summary>firewall 的寫入：把這幾列加進去</summary>
    public void InsertFirewallList(IReadOnlyList<firewall> rows)
    {
        shared.firewalls.AddRange(rows);
        shared.SaveChanges();
    }

    #endregion
}
