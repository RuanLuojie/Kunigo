using Kunigo.Database;
using Kunigo.MailJob.Extensions;

Console.OutputEncoding = System.Text.Encoding.UTF8;

var builder = Host.CreateApplicationBuilder(new HostApplicationBuilderSettings
{
    Args = args,
    ContentRootPath = AppContext.BaseDirectory,
});

var database = new DatabaseSettings(builder.Configuration, "Kunigo.MailJob", "mailjob", "mailjob", 3);
if (database.Fault is { } fault)
{
    Console.WriteLine(fault);

    return 1;
}

builder.Logging
    .AddFilter("Microsoft.Hosting.Lifetime", LogLevel.Warning)
    .AddFilter("Microsoft.EntityFrameworkCore", LogLevel.Warning)
    .AddFilter("Microsoft.EntityFrameworkCore.Database.Command", LogLevel.None)
    .AddFilter("Microsoft.EntityFrameworkCore.Update", LogLevel.None)
    .AddFilter("Microsoft.EntityFrameworkCore.Query", LogLevel.None)
    .AddFilter("System.Net.Http.HttpClient", LogLevel.Warning);

builder.Services
    .DatabaseModule(database)
    .StoreModule()
    .LogicModule()
    .ServiceModule()
    .RoundModule();

await new DatabaseVersion(database, "shared").WaitAsync(Console.WriteLine, null, CancellationToken.None);

Console.WriteLine("Kunigo 的寄信程式開好了");

builder.Build().Run();

return 0;
