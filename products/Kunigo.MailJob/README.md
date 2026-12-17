# Kunigo.MailJob

寄信程式：資料庫排進來的每一封信，照管理員設的寄件服務（SMTP、Resend）寄出去。一個寄件服務回錯就換下一個；交出去後不知道寄出去沒的，不自動重寄，留給管理員決定。網路上的人連不到它，它也不開任何埠。

## 設定

`.env` 只放怎麼連到 mail 庫（環境變數），用 `kunigo` 帳號：

```
ConnectionStrings__Mail=Host=localhost;Port=5432;Database=mail;Username=kunigo;Password=…
```

寄件服務的種類、順序、主機、帳號、密碼或 API 金鑰都在 mail 庫的 `sender.sender`，一個寄件服務一列，存了就生效。一個都沒設時信照樣排著，設好就寄。

## 執行

整套一起跑（資料庫、站台、寄信、資安）：照專案根目錄的 README。

本機：連線字串放 `dotnet user-secrets`（專案 `src/Kunigo.MailJob`），然後

```
dotnet run --project src/Kunigo.MailJob
```
