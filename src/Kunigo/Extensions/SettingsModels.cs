using Microsoft.EntityFrameworkCore;

namespace Models.Shared
{
    /// <summary>shared 庫：寄件服務、Cloudflare 的啟用照送來的值寫</summary>
    public partial class SharedDbContext
    {
        /// <summary>啟用照寫：寄件服務和 Cloudflare 連線的 is_active 每次都照送來的值寫</summary>
        partial void OnModelCreatingPartial(ModelBuilder modelBuilder)
        {
            modelBuilder.Entity<sender>().Property(row => row.is_active).ValueGeneratedNever();
            modelBuilder.Entity<connection>().Property(row => row.is_active).ValueGeneratedNever();
        }
    }
}
