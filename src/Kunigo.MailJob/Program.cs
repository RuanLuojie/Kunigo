using Kunigo.MailJob.Extensions;

// 寄信程式：資料庫排進來的每一封信，照管理員設的寄件服務（SMTP、Resend）寄出去，結果寫回 mail 庫。
// 有信排進來就被資料庫的通知叫醒，沒收到通知也每 60 秒自己查一次。
// 設定檔跟著執行檔走：容器啟動時工作目錄不一定是執行檔所在的目錄。
// 記錄照 UTF-8 寫出：Windows 主控台預設的字碼頁會把中文變成亂碼
Console.OutputEncoding = System.Text.Encoding.UTF8;

var builder = Host.CreateApplicationBuilder(new HostApplicationBuilderSettings
{
    Args = args,
    ContentRootPath = AppContext.BaseDirectory,
});

// 注入（Extensions/ServiceExtensions.cs）：資料庫、Store、Logic、Service、入口
builder.Services
    .DatabaseModule(builder.Configuration)
    .StoreModule()
    .LogicModule(builder.Configuration)
    .ServiceModule()
    .RoundModule(builder.Configuration);

builder.Build().Run();
