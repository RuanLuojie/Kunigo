# Kunigo.Database

三支程式怎麼連資料庫：

- 讀自己的設定檔 `settings/<程式>/settings.json`，環境變數（例：`Database__Host`）蓋過設定檔
- 確認資料庫和程式是同一版；連不上、還沒更新時寫出原因和怎麼做，等到好了才開始

`Kunigo`、`Kunigo.MailJob`、`Kunigo.EdgeJob` 都用它。
