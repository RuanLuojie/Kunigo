# Kunigo.Job

背景程式共用的那一段，Kunigo.MailJob 和 Kunigo.EdgeJob 都用它：

- 入口（`RoundWorker`）：被資料庫的通知叫醒、沒收到通知也定時醒來，做一輪
- 監聽（`Listener`）：聽資料庫的通知，斷了 60 秒後重連
- 寫 JSON 的格式（`Json`）：中文、符號照原字寫出
