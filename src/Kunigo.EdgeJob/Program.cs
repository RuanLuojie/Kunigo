using Kunigo.EdgeJob.Extensions;

// Kunigo.EdgeJob：照資料庫把公司網域前面那一層（Cloudflare）換上設定，三塊各自跑：
// 黑名單同步（黑名單變了、名單上下一筆到期時整份換掉）；公司信箱轉寄（辦好的人開轉寄，停用、刪除的人停收；收信程式和對照放上去）。結果寫回 edge 庫。
// 公司信箱收信（每 120 秒把收信程式存在 Cloudflare 的信拿回來，交給 mail 庫收進收信人的收件匣）。
// 前兩塊有變動就被資料庫的通知叫醒，沒收到通知也每 60 秒自己查一次。
// 設定檔跟著執行檔走：容器啟動時工作目錄不一定是執行檔所在的目錄。
// 記錄照 UTF-8 寫出：Windows 主控台預設的字碼頁會把中文變成亂碼
Console.OutputEncoding = System.Text.Encoding.UTF8;

// 收到的信會用 Big5、GBK、Shift_JIS 這些編碼寫：.NET 預設只認得 UTF-8 這幾種，其他的要先登記才解得開
System.Text.Encoding.RegisterProvider(System.Text.CodePagesEncodingProvider.Instance);

var builder = Host.CreateApplicationBuilder(new HostApplicationBuilderSettings
{
    Args = args,
    ContentRootPath = AppContext.BaseDirectory,
});

// 注入（Extensions/ServiceExtensions.cs）：資料庫、Store、Logic、Service、入口
builder.Services
    .DatabaseModule(builder.Configuration)
    .StoreModule(builder.Configuration)
    .LogicModule()
    .ServiceModule()
    .RoundModule(builder.Configuration);

builder.Build().Run();
