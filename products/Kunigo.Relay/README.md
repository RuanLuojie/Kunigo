# Kunigo.Relay

交回連接的那一頁：架站的人在自己的站台按 Cloudflare 的「連接」、在 Cloudflare 同意之後，先回到 https://kunigo.ruanlj.com/ ，看清楚是自己的站台，再按「交給這個站台」。

- Cloudflare 只准回到登記過的網址，每一個人的站台網址都不一樣，所以都先回到這一頁
- 這一頁只有一個網頁檔，不存任何東西，也不把網址送到別的地方；授權要有站台自己手上的驗證碼才換得到

自己架站的人不用做這裡的任何一步。

## 放上 Cloudflare

要有 `ruanlj.com` 所在的那個 Cloudflare 帳號。在 `Kunigo/public` 裡：

```
npx wrangler deploy --config products/Kunigo.Relay/Cloudflare/wrangler.jsonc
```

會多一個 Worker `kunigo-relay` 和一筆 `kunigo.ruanlj.com` 的 DNS 紀錄，`ruanlj.com` 其他的紀錄不動。

## 在 Cloudflare 登記的內容

Cloudflare 帳號的 Manage account → OAuth clients → Create client：

| 欄位 | 填什麼 |
|---|---|
| Client name | Kunigo |
| Logo | `src/Kunigo/wwwroot/icon-512.png` |
| Client URL | https://kunigo.ruanlj.com |
| Response type | Code |
| Grant type | Authorization Code、Refresh Token |
| Token authentication method | None |
| Redirect URLs | https://kunigo.ruanlj.com/ |
| Scopes | `database/Postgres/databases/shared/schemas/connection/seed/connection.sql` 的 `scope` 那一串 |

建好會給一個 Client ID，寫進同一個檔的 `client_id`。
