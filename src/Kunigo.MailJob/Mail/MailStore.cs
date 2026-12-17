using Microsoft.EntityFrameworkCore;
using Models.Mail;

namespace Kunigo.MailJob.Mail;

/// <summary>寄信資料存取：mail 庫的 vw_mail（每一封信現在走到哪裡、要交給寄件服務的內容）、vw_sender（寄件服務），寫 mail（start、result）</summary>
public class MailStore(MailDbContext db)
{
    #region 統一的查詢來源

    /// <summary>每一封信</summary>
    private IQueryable<vw_mail> ValidMails => db.vw_mails;

    /// <summary>每一個寄件服務</summary>
    private IQueryable<vw_sender> ValidSenders => db.vw_senders;

    #endregion

    #region 專用查詢方法

    /// <summary>某一個狀態、有寄件服務可試的信，照寫進來的先後</summary>
    /// <param name="state">狀態，例：queued</param>
    public List<vw_mail> QueryMailItems(string state) =>
        [.. ValidMails.Where(row => row.state == state && row.sender_id != null).OrderBy(row => row.created_at)];

    /// <summary>一封信；找不到是空的</summary>
    /// <param name="id">信的編號</param>
    public vw_mail? QueryMailItem(Guid id) =>
        ValidMails.FirstOrDefault(row => row.id == id);

    /// <summary>一個寄件服務；找不到是空的</summary>
    /// <param name="id">寄件服務的編號</param>
    public vw_sender? QuerySenderItem(int id) =>
        ValidSenders.FirstOrDefault(row => row.id == id);

    /// <summary>每一個寄件服務</summary>
    public List<vw_sender> QuerySenderItems() => [.. ValidSenders.OrderBy(row => row.position).ThenBy(row => row.id)];

    #endregion

    #region 基本 CRUD 操作

    /// <summary>mail 唯一的寫入：編號指得到的列整列換成送來的值（建立時刻不動），編號是空的新增</summary>
    /// <remarks>寫不進去（例：同一封信同一次已經有 start）時丟出資料庫的錯誤，送來的列一併放掉，同一個 DbContext 還能接著寫。</remarks>
    /// <param name="rows">要寫的每一列</param>
    public void InsertMailList(IReadOnlyList<mail> rows)
    {
        var ids = rows.Where(row => row.id != Guid.Empty).Select(row => row.id).ToList();
        var held = db.mail.Where(row => ids.Contains(row.id)).ToList();

        // 指得到的列：送來的值蓋上去，建立時刻不動
        foreach (var pair in held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)))
        {
            db.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            db.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        }

        // 編號是空的是新的
        db.mail.AddRange(rows.Where(row => row.id == Guid.Empty));

        try
        {
            db.SaveChanges();
        }
        catch (DbUpdateException)
        {
            db.ChangeTracker.Clear();
            throw;
        }
    }

    #endregion
}
