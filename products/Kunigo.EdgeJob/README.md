# Kunigo.EdgeJob

資安程式：把 Kunigo 的防火牆、黑名單、公司信箱放上 Cloudflare，並放好 IP 資料：

- 防火牆：把黑名單整份寫進 Cloudflare 的 IP 清單 `kunigo_block`，在帳號底下的每一個網域放擋黑名單、擋請求內容的規則；站台網址的那個網域另外開 Cloudflare 免費的受管規則和登入頁的速率限制。管理員自己的規則和清單不動
- 公司信箱轉寄：人員辦好了，在 Cloudflare 登記他的本人信箱、建「公司信箱轉寄到本人信箱」的規則；人員停用或刪除，公司信箱停收；註冊用信箱開了建轉寄規則，刪了把規則刪掉
- 公司信箱收信：把收信程式（Email Worker `kunigo-mail`）和存信的地方（Workers KV `kunigo-mail`）放上 Cloudflare，寄到公司信箱的信存一份、同時轉到本人信箱；每 120 秒把存著的信拿回來，交給資料庫收進收信人 WebMail 的收件匣
- Cloudflare 的授權：到期前換新
- IP 資料：IP 屬於哪個國家、哪一家網路（DB-IP Lite），資料檔在 `Range`，跟著 Kunigo 的新版一起換

要做什麼都自己從資料庫讀，做完把結果寫回去。網路上的人連不到它，它也不開任何埠。沒有連接 Cloudflare 或停用時，只放 IP 資料。

## 設定

`settings/Kunigo.EdgeJob/settings.json`：資料庫在哪裡、這支程式自己的帳號 `edgejob` 的密碼；建資料庫時自動寫好，每一格的意思看旁邊的 `settings.example.json`。

Cloudflare 的連線在 shared 庫的 `connection.connection`。管理員在監控台的「設定」按 Cloudflare 的「連接」、在 Cloudflare 同意，授權就存進去，存進去的那一刻就鎖住。

## 執行

照專案根目錄的 `README.md`。
