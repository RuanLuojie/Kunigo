using Microsoft.EntityFrameworkCore;
using Models.Service;

namespace Kunigo.Areas.Saas.Store;

/// <summary>Design 唯一碰資料庫和檔案的型別：讀 service 庫的 vw_design，寫 design；讀放進樣品那一頁的程式</summary>
/// <remarks>客戶的網址、留言、改好了、確認，一件一列；現在怎樣由 vw_design 算。樣品本身在 pm（PmStore）。</remarks>
public class DesignStore(ServiceDbContext service, IWebHostEnvironment site)
{
    #region 專用查詢方法

    /// <summary>單一：某一種列裡編號指到的那一列，整列都讀（含檔案的內容）；沒有是空的</summary>
    /// <param name="type">哪一種列（vw_design 的 type）</param>
    /// <param name="id">那一列的編號</param>
    public vw_design? QueryDesignItem(string type, string id) =>
        service.vw_designs.FirstOrDefault(row => row.type == type && row.id == id);

    /// <summary>列表：一個案件的某一種列，照發生的順序；檔案的內容不讀</summary>
    /// <param name="type">哪一種列（vw_design 的 type）</param>
    /// <param name="caseId">哪一個案件</param>
    public List<vw_design> QueryDesignItems(string type, int caseId) =>
        [.. service.vw_designs.Where(row => row.type == type && row.case_id == caseId).OrderBy(row => row.created_at).ThenBy(row => row.no).Select(row => new vw_design
        {
            type = row.type,
            id = row.id,
            case_id = row.case_id,
            note_id = row.note_id,
            no = row.no,
            version = row.version,
            us = row.us,
            guest = row.guest,
            actor_no = row.actor_no,
            who = row.who,
            at_text = row.at_text,
            body = row.body,
            page = row.page,
            sign = row.sign,
            screen = row.screen,
            spot = row.spot,
            x = row.x,
            y = row.y,
            edited = row.edited,
            gone = row.gone,
            done = row.done,
            pictures = row.pictures,
            files = row.files,
            name = row.name,
            created_at = row.created_at,
        })];

    /// <summary>放進樣品每一頁最前面的程式（wwwroot/Saas/js/DesignFrame.js）</summary>
    public string QueryFrameScript()
    {
        using var held = new StreamReader(site.WebRootFileProvider.GetFileInfo("Saas/js/DesignFrame.js").CreateReadStream());

        return held.ReadToEnd();
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>design 的寫入：編號是 0 的新增，有編號的整列換成送來的值（created_at 不換）</summary>
    /// <param name="rows">要寫的每一列</param>
    public void InsertDesignList(IReadOnlyList<design> rows)
    {
        var ids = rows.Where(row => row.id != 0).Select(row => row.id).ToList();
        var held = service.designs.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)).ToList().ForEach(pair =>
        {
            service.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            service.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        });

        // 編號是 0 的是新的
        service.designs.AddRange(rows.Where(row => row.id == 0));

        service.SaveChanges();
    }

    /// <summary>design 的刪除：把這幾列刪掉</summary>
    /// <param name="ids">要刪的編號</param>
    public void DeleteDesignList(IReadOnlyList<long> ids) =>
        service.designs.Where(row => ids.Contains(row.id)).ExecuteDelete();

    #endregion
}
