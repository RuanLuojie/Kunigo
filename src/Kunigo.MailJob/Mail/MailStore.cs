using Microsoft.EntityFrameworkCore;
using Models.Shared;

namespace Kunigo.MailJob.Mail;

/// <summary>寄信資料存取：讀 vw_mail 裡排著要寄的信、vw_sender，寫 mail、sender</summary>
public class MailStore(SharedDbContext db)
{
    /// <summary>排著要寄的信：照寄的順序列出每一封</summary>
    public List<vw_mail> QueryMailItems() => [.. db.vw_mails.Where(row => row.type == "queue").OrderBy(row => row.position)];

    /// <summary>排著要寄的信：拿出一封</summary>
    public vw_mail? QueryMailItem(Guid id) =>
        db.vw_mails.FirstOrDefault(row => row.type == "queue" && row.id == id);

    /// <summary>寄件服務：拿出一個的種類、主機、帳號、密碼或金鑰</summary>
    public vw_sender? QuerySenderItem(int id) =>
        db.vw_senders.FirstOrDefault(row => row.id == id);

    /// <summary>寄件服務：列出每一個</summary>
    public List<vw_sender> QuerySenderItems() => [.. db.vw_senders];

    /// <summary>sender 的寫入：編號是 0 的新增，有編號的整列換成送來的值（沒送新的權杖就留著原本的）</summary>
    public void InsertSenderList(IReadOnlyList<sender> rows)
    {
        db.senders.UpdateRange(rows);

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

    /// <summary>寄的紀錄：記下寄的每一次（start）和結果（result）</summary>
    public void InsertMailList(IReadOnlyList<mail> rows)
    {
        var ids = rows.Where(row => row.id != Guid.Empty).Select(row => row.id).ToList();
        var held = db.mail.Where(row => ids.Contains(row.id)).ToList();

        foreach (var pair in held.Join(rows, one => one.id, row => row.id, (one, row) => (Held: one, Sent: row)))
        {
            db.Entry(pair.Held).CurrentValues.SetValues(pair.Sent);
            db.Entry(pair.Held).Property(one => one.created_at).IsModified = false;
        }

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
}
