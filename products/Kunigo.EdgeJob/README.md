# Kunigo.EdgeJob

照資料庫把公司網域前面那一層（Cloudflare）換上設定，做三件事：

- 黑名單同步：黑名單變了，就整份換掉 Cloudflare 的 IP 清單和每個網域擋黑名單的那一條規則；名單上下一筆到期時再同步一次
- 公司信箱轉寄：人員辦好了，在 Cloudflare 登記他的本人信箱、建「公司信箱轉寄到本人信箱」的規則；人員停用或刪除，公司信箱停收；註冊用信箱開了建轉寄規則，刪了把規則刪掉
- 公司信箱收信：把收信程式（Email Worker `kunigo-mail`）和存信的地方（Workers KV `kunigo-mail`）放上 Cloudflare，寄到公司信箱的信存一份、同時轉到本人信箱；每 120 秒把存著的信拿回來，交給 mail 庫收進收信人 WebMail 的收件匣

要做什麼都自己從資料庫讀。網路上的人連不到它，它也不開任何埠。

## 設定

`.env` 只放怎麼連到資料庫（環境變數），用 `kunigo` 帳號：

```
ConnectionStrings__Edge=Host=localhost;Port=5432;Database=edge;Username=kunigo;Password=…
ConnectionStrings__Person=Host=localhost;Port=5432;Database=person;Username=kunigo;Password=…
ConnectionStrings__Access=Host=localhost;Port=5432;Database=access;Username=kunigo;Password=…
ConnectionStrings__Event=Host=localhost;Port=5432;Database=event;Username=kunigo;Password=…
ConnectionStrings__Mail=Host=localhost;Port=5432;Database=mail;Username=kunigo;Password=…
```

person、access、event 三條只用來聽通知：人員有變動、有人登入成功、黑名單變了。mail 那一條只用來呼叫 `mail.receive`，把收到的信交給 mail 庫收下。

Cloudflare 的權杖和設定在 edge 庫的 `connection.connection`（type 是 `cloudflare` 那一列）。權杖、帳號、IP 清單和兩條規則在 Kunigo 的服務設定（Cloudflare）填，存進去的那一刻權杖就鎖住。權杖要勾：Account Settings 的 Read、Account Filter Lists 的 Edit、Email Routing Addresses 的 Edit、Workers Scripts 的 Edit、Workers KV Storage 的 Edit、Zone 的 Read、Zone WAF 的 Edit、Email Routing Rules 的 Edit。每個網域的自訂規則裡缺擋黑名單或擋請求內容那一條，同步時自己建。沒有這一列或停用時，三件事都不做。權杖還沒有 Workers 那兩項時，收信程式放不上去，公司信箱照舊只轉寄到本人信箱。

那一列的 settings：

| 鍵 | 用在 | 例 |
|---|---|---|
| `account_id` | 黑名單的 IP 清單、列帳號底下的網域、拿存在 Workers KV 的信 | `0123456789abcdef0123456789abcdef` |
| `block_list_id` | 黑名單整份換掉的 IP 清單 | `fedcba9876543210fedcba9876543210` |
| `block_rule_ref` | 每個網域自訂規則裡擋黑名單那一條的 ref | `kunigo_block` |
| `detect_rule_ref` | 每個網域自訂規則裡擋請求內容（看請求內容的偵測規則）那一條的 ref；沒有啟用中的內容規則時那一條被關掉 | `kunigo_detect` |

## 執行

整套一起跑（資料庫、站台、寄信、資安）：照專案根目錄的 README。

本機：連線字串放 `dotnet user-secrets`（專案 `src/Kunigo.EdgeJob`），然後

```
dotnet run --project src/Kunigo.EdgeJob
```
