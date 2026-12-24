# Kunigo.MailJob

寄信程式：資料庫排進來的每一封信，照管理員設的寄件服務（SMTP、Resend）寄出去。一個寄件服務回錯就換下一個；交出去後不知道寄出去沒的，不自動重寄，留給管理員決定。網路上的人連不到它，它也不開任何埠。

## 設定

`settings/Kunigo.MailJob/settings.json`：資料庫在哪裡、這支程式自己的帳號 `mailjob` 的密碼；建資料庫時自動寫好，每一格的意思看旁邊的 `settings.example.json`。

寄件服務的種類、順序、主機、帳號、密碼、Resend 的權杖都在 shared 庫的 `sender.sender`，一個寄件服務一列，存了就生效。一個都沒設時信照樣排著，設好就寄。

## 執行

照專案根目錄的 `README.md`。
