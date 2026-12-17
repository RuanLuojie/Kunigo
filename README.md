# Kunigo

公司人員用公司信箱登入的入口網站：登入、加入裝置、我的裝置，登入後照角色用得到的功能（WebMail、通訊、組織與人員、信件、註冊用信箱、黑名單、監控台、客戶與案件）。授權 AGPL-3.0。

## 在自己電腦跑起來

要先裝好 Docker。

1. 在專案根目錄複製 `.env.example` 成 `.env`，每一個值各填一長串自己產生的亂碼
2. 在專案根目錄執行：

   ```
   docker compose -f deploy/Local/compose.yaml --env-file .env up -d --build
   ```

3. 瀏覽器開 http://localhost:5080，填公司名稱、公司網域、你的名字、公司信箱、密碼，按「建立並進入」

第一次啟動要建資料庫，幾分鐘到半小時，看硬碟快慢；之後啟動幾秒。資料放在 `out/run/Postgres/`，先停掉（`docker compose -f deploy/Local/compose.yaml --env-file .env down`）再刪掉這個資料夾就是重新開始；Linux 上這個資料夾屬於資料庫容器的帳號，要用 `sudo rm -rf out/run/Postgres`。

## 產品

| 產品 | 做什麼 | PLAN |
|---|---|---|
| Kunigo | 站台 | [products/Kunigo/PLAN.md](products/Kunigo/PLAN.md) |
| Kunigo.MailJob | 寄信 | [products/Kunigo.MailJob/PLAN.md](products/Kunigo.MailJob/PLAN.md) |
| Kunigo.EdgeJob | 同步黑名單和公司信箱到 Cloudflare | [products/Kunigo.EdgeJob/PLAN.md](products/Kunigo.EdgeJob/PLAN.md) |
| 本機跑起來 | 資料庫、站台、寄信、資安一起跑 | [deploy/Local/PLAN.md](deploy/Local/PLAN.md) |

## 改資料庫之後重新產生模型

資料庫跑著時，在專案根目錄：

```
KUNIGO_PASSWORD=<.env 裡的值> dotnet run --project tools/BuildModels
```
