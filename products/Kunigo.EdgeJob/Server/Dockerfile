# 正式機從 release 建 Kunigo.EdgeJob 的映像檔：建置檔由 GitHub Actions 用 dotnet publish 建好放在 out/release/Kunigo.EdgeJob/Server/，這裡只包執行環境，不帶原始碼。
# 這支程式不收連線、不開埠，只連資料庫和 Cloudflare，用不含 ASP.NET 的 .NET 執行環境就夠。
FROM mcr.microsoft.com/dotnet/runtime:10.0
WORKDIR /app

COPY out/release/Kunigo.EdgeJob/Server/ .

# 官方映像已內建非 root 的 app 使用者（APP_UID），不另建帳號。
USER $APP_UID

ENTRYPOINT ["dotnet", "Kunigo.EdgeJob.dll"]
