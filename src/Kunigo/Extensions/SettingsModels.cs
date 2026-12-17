using Microsoft.EntityFrameworkCore;

// 監控台的設定寫的兩張表：is_active 在資料庫預設是 true，產生的模型因此把 false 當成「沒給、用預設」；
// 這裡改成每次都照送來的值寫，停用的才寫得進去。產生的模型不手改，所以寫在產生的資料夾外面。

namespace Models.Mail
{
    /// <summary>mail 庫：寄件服務的啟用照送來的值寫</summary>
    public partial class MailDbContext
    {
        /// <summary>is_active 每次都照送來的值寫</summary>
        /// <param name="modelBuilder">模型</param>
        partial void OnModelCreatingPartial(ModelBuilder modelBuilder) =>
            modelBuilder.Entity<sender>().Property(row => row.is_active).ValueGeneratedNever();
    }
}

namespace Models.Edge
{
    /// <summary>edge 庫：Cloudflare 的啟用照送來的值寫</summary>
    public partial class EdgeDbContext
    {
        /// <summary>is_active 每次都照送來的值寫</summary>
        /// <param name="modelBuilder">模型</param>
        partial void OnModelCreatingPartial(ModelBuilder modelBuilder) =>
            modelBuilder.Entity<connection>().Property(row => row.is_active).ValueGeneratedNever();
    }
}
