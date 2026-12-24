# Kunigo

公司人員用公司信箱登入的入口網站：登入、加入裝置、我的裝置，登入後照角色用得到的功能（WebMail、通訊、組織與人員、信件、註冊用信箱、黑名單、監控台、客戶與案件）。授權 AGPL-3.0。

Kunigo 裝在自己的電腦或伺服器上，只有這台電腦連得到它；要給別人用，把自己的網域轉過來。Windows、Linux 都可以，電腦要有 4 GB 以上的記憶體；樹莓派還沒有量過。

裝的方式有兩種，做出來的站台一樣：電腦上已經有 Docker 的，照「用 Docker 裝」；沒有的，照「直接裝」。

## 下載

打開 https://github.com/RuanLuojie/Kunigo/releases ，在最上面那一版下載 `Kunigo-<版本>.tar.gz`（例：`Kunigo-0.1.0.tar.gz`；檔名有 `build` 的那一個不用）。解開，進到裡面；0.1.0 換成你下載的版本。之後的指令都在這個 `Kunigo` 資料夾裡執行。

Windows：在開始功能表找「PowerShell」，按右鍵選「以系統管理員身分執行」，之後的指令都在這個視窗打

```
tar -xzf "$HOME\Downloads\Kunigo-0.1.0.tar.gz" -C C:\
cd C:\Kunigo
```

Linux：用一般的帳號，不要用 root；把檔放在自己的家目錄，在那裡執行

```
tar -xzf Kunigo-0.1.0.tar.gz
cd Kunigo
```

## 用 Docker 裝

1. 執行：

   ```
   docker compose up -d
   ```

   寫的是 `setup` 沒有成功（`service "setup" didn't complete successfully`）：執行 `docker compose logs setup`，照上面寫的做，再執行一次。

   寫的是 `port is already allocated` 或 `address already in use`：5080 有別的程式在用。在 `Kunigo` 資料夾新增一個檔叫 `.env`，裡面寫一行 `PORT=5081`（換成沒有人用的數字），再執行一次；下面的 5080 都換成那個數字。

2. 執行下面這一行，印出開始使用的網址，接著做「第一次打開」：

   ```
   docker compose logs site
   ```

電腦開機、Docker 起來之後，Kunigo 自己跟著起來。停掉：`docker compose down`，資料留著。

## 直接裝

1. 裝 Postgres（放資料的程式，16 以上）和 ASP.NET Core Runtime 10（跑 Kunigo 的程式）。

   Windows：
   - Postgres：打開 https://www.postgresql.org/download/windows/ ，按「Download the installer」，下載 17 版，一路按下一步。中間會要你設一組 postgres 的密碼，記下來；最後問要不要開 Stack Builder，取消勾選。
   - ASP.NET Core Runtime：打開 https://dotnet.microsoft.com/download/dotnet/10.0 ，在「ASP.NET Core Runtime」那一塊的 Windows 那一列按「Hosting Bundle」，下載後打開安裝。

   Linux：下面是 Ubuntu 24.04 的指令；其他的 Linux 照 https://learn.microsoft.com/dotnet/core/install/linux 裝 `aspnetcore-runtime-10.0`

   ```
   sudo apt-get update
   sudo apt-get install -y postgresql postgresql-contrib aspnetcore-runtime-10.0
   ```

2. 執行下面這一行。它建好資料庫、寫好設定檔、打開 Kunigo，之後電腦開機自己開；最後印出開始使用的網址，接著做「第一次打開」。

   Windows（中間會問剛才記下來的 postgres 密碼）：

   ```
   powershell -ExecutionPolicy Bypass -File windows.ps1
   ```

   Linux：

   ```
   sudo sh linux.sh
   ```

停下來的：照它寫的原因改好，再執行一次同一行，會接著做完。

- 寫的是埠有別的程式在用：用記事本打開 `settings/Kunigo/settings.json`，把 `5080` 改成沒有人用的數字（例：5081），再執行一次；下面的 5080 都換成那個數字
- Windows 印出來的中文是亂碼：這台電腦的系統地區設定不是中文。執行 `Set-WinSystemLocale zh-TW`，重新開機，再執行一次
- Postgres 裝在別台電腦：那一台要先准許這台電腦連進去。Windows 先執行 `$env:PGHOST = '<那一台的名稱或 IP>'`；Linux 執行 `sudo PGHOST=<那一台的名稱或 IP> sh linux.sh`

停掉 Kunigo，開機也不再開：同一行，最後面加上 `off`。再打開，執行原本那一行。

## 第一次打開

1. 給別人用的，先照下面的「接上網域」把網域轉到 Kunigo；只在這台電腦上用的，跳過這一步。
2. 用瀏覽器打開印出來的網址，填公司名稱、公司網域、姓名、公司信箱、密碼，按「建立並進入」：
   - 只在這台電腦上用：開 `http://localhost:5080/start?code=` 開頭的那一條
   - 給別人用：開 `https://<你的網域>/start?code=` 開頭的那一條，把 `<你的網域>` 換成你的網域

之後直接開 http://localhost:5080 或 `https://<你的網域>`。

網址找不到了：還沒有建立第一個人之前，再執行一次印出它的那一行，就會再印一次。

## 接上網域

在放 Kunigo 的電腦上，用你現在接網域的程式，把一個網域（例：`kunigo.example.com`）轉到 `http://localhost:5080`。網域、https 的憑證由那個程式負責。轉的時候要帶兩樣：

- 訪客打的網域：`Host`
- 訪客的 IP：`X-Forwarded-For`，接在原本的後面

nginx：在那個網域的 `server` 裡放這一段，再重新載入 nginx。

```nginx
location / {
    proxy_pass http://127.0.0.1:5080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    client_max_body_size 30m;
}
```

Cloudflare 通道：在 Cloudflare 打開「Networking」→「Tunnels」，選那條通道，在「Routes」按「Add route」→「Published application」，填網域，「Service URL」填 `http://localhost:5080`；上面兩樣 Cloudflare 自己會帶。

Kunigo 用 Docker 跑、接網域的程式也跑在容器裡：把 Kunigo 接進那個程式的網路。

1. 執行下面這一行，把 `<容器名稱>` 換成那個程式的容器，印出它的網路名稱：

   ```
   docker inspect --format '{{range $name, $one := .NetworkSettings.Networks}}{{println $name}}{{end}}' <容器名稱>
   ```

   - 印出 `host`：不用往下做，照上面的 `localhost:5080` 接
   - 印出 `bridge`：執行下面四行，網路名稱就是 `web`；那個容器以後重新建立時，加上 `--network web`

     ```
     docker network create web
     docker network connect web <容器名稱>
     docker network disconnect bridge <容器名稱>
     docker restart <容器名稱>
     ```

2. 在 `Kunigo` 資料夾新增一個檔叫 `compose.override.yaml`，寫下面這些，把兩個 `<網路名稱>` 換成印出來的名稱；印出好幾個的，每一個都在這兩個地方各寫一份。

   ```yaml
   services:
     site:
       networks:
         <網路名稱>:
           aliases: [kunigo]
   networks:
     <網路名稱>:
       external: true
   ```

3. 執行 `docker compose up -d`。
4. 把上面的 `localhost:5080`、`127.0.0.1:5080` 換成 `kunigo:5080`，其他一樣。

接好之後用網域打開 Kunigo。看到的是「這個站台的網址是…」：接網域的程式沒有帶訪客打的網域，補上 `Host` 那一行。沒有帶訪客的 IP：「監控台」的「注意事項」會寫要補哪一行。

在「監控台」→「設定」→「公司」改「站台網址」時，新的網址打不開 Kunigo 就存不進去，寫出要補哪一行。

填錯了進不去：在放 Kunigo 的電腦上打開 http://localhost:5080，登入後改回來。

## 資料和密碼放在哪裡

- 資料：在 Postgres 的 `shared`、`kunigo` 兩個資料庫；用 Docker 的，檔案在 `Kunigo` 資料夾的 `run/Postgres`
- 設定檔：`settings` 裡一支程式一個 `settings.json`，寫資料庫在哪裡、那支程式的密碼、站台的埠；密碼是建資料庫時自動產生的

設定檔不見了：執行裝的那一行，會換一組新的密碼、重新寫好；資料都不動。用 Docker 的執行：

```
docker compose run --rm setup -f database/Postgres/settings.sql
docker compose restart site mailjob edgejob
```

## 更新

有沒有新版：看 https://github.com/RuanLuojie/Kunigo/releases ，最上面那一版的編號比「監控台」→「設定」→「更新」寫的大，就是有。底下寫改了什麼、換了之後要自己做什麼。

資料、設定檔、自己加的資料表都留著，正在用的人不用重新登入。有自己加的畫面的，先照「從原始碼建」建出新版的 `Kunigo-<版本>.tar.gz`，下面用那一個。

下載新版的 `Kunigo-<版本>.tar.gz`，放進 `Kunigo` 資料夾，在那裡執行下面這一行；用 Docker 的也是這一行。0.2.0 換成你下載的版本。它停掉 Kunigo、更新資料庫、換上新的程式、再打開。

Windows（用系統管理員開的 PowerShell；沒有用 Docker 的，中間會問 postgres 的密碼）：

```
powershell -ExecutionPolicy Bypass -File windows.ps1 Kunigo-0.2.0.tar.gz
```

Linux：

```
sudo sh linux.sh Kunigo-0.2.0.tar.gz
```

最後寫「Kunigo 開好了」就是換好了。停下來的：照它寫的原因改好，再執行一次同一行，會接著做完。

想先把資料留一份：更新之前執行下面這兩行，在這個資料夾存成兩個檔，要用的時候用 Postgres 的 `pg_restore` 放回去。用 Docker 的不用執行，`docker compose down` 之後把 `run/Postgres` 資料夾複製到別的地方。

Windows：

```
& 'C:\Program Files\PostgreSQL\17\bin\pg_dump' -h localhost -U postgres -Fc -f shared.dump shared
& 'C:\Program Files\PostgreSQL\17\bin\pg_dump' -h localhost -U postgres -Fc -f kunigo.dump kunigo
```

Linux：

```
sudo -u postgres pg_dump -Fc shared > shared.dump
sudo -u postgres pg_dump -Fc kunigo > kunigo.dump
```

## 加自己的畫面

自己的東西放在原始碼的這兩個資料夾，Kunigo 的新版不會動到：

- `src/Kunigo/Own/`：程式、畫面、建自己資料表的 SQL
- `src/Kunigo/wwwroot/Own/`：圖、樣式、腳本；網址是 `/Own/<檔名>`

程式的 `namespace` 是 `Kunigo.Own`，名稱用 `Own` 開頭。

瀏覽器只載入自己站台的東西，擋掉被塞進頁面的程式，自己的畫面也一樣：

- 腳本寫成檔放進 `wwwroot/Own/`，在畫面最下面用 `@section Scripts { <script src="/Own/shop.js"></script> }` 載入；直接寫在頁面裡的 `<script>` 和標籤上的 `onclick` 不會跑，改在腳本檔裡用 `addEventListener`
- 圖、字型、樣式檔也放進 `wwwroot/Own/`；標籤上的 `style` 可以用
- 那一頁一定要顯示別的網站的圖：在畫面最上面的 `@{ }` 裡寫 `Kunigo.Security.Page.PagePolicy.Opens(Context.Response, "img-src");`

先照「從原始碼建」的第 1、2 步準備好。下面的例子多一頁「分店」，列出自己資料表裡的分店。

1. 建自己的資料表。新增 `src/Kunigo/Own/shop.sql`，自己的表和 view 放在自己的 schema（這裡是 `shop`），開給站台的帳號 `kunigo` 讀：

   ```sql
   CREATE SCHEMA shop;
   GRANT USAGE ON SCHEMA shop TO kunigo;

   CREATE TABLE shop.shop (id serial PRIMARY KEY, name varchar(100) NOT NULL);
   INSERT INTO shop.shop (name) VALUES ('台北店'), ('高雄店');
   GRANT SELECT ON shop.shop TO kunigo;

   CREATE VIEW shop.vw_shop WITH (security_invoker = true) AS SELECT id, name FROM shop.shop;
   GRANT SELECT ON shop.vw_shop TO kunigo;
   ```

   在原始碼的資料夾裡執行。Windows：

   ```
   & 'C:\Program Files\PostgreSQL\17\bin\psql' -h localhost -U postgres -d shared -v ON_ERROR_STOP=1 -f src/Kunigo/Own/shop.sql
   ```

   Linux：

   ```
   sudo -u postgres psql -d shared -v ON_ERROR_STOP=1 < src/Kunigo/Own/shop.sql
   ```

   用 Docker：把 `shop.sql` 複製到 `Kunigo` 資料夾，在那裡執行：

   ```
   docker compose cp shop.sql postgres:/tmp/shop.sql
   docker compose exec postgres psql -U postgres -d shared -v ON_ERROR_STOP=1 -f /tmp/shop.sql
   ```

2. 新增 `src/Kunigo/Own/OwnShop.cs`：

   ```csharp
   using Kunigo.Areas.Saas.Core;
   using Microsoft.AspNetCore.Mvc;
   using Microsoft.EntityFrameworkCore;
   using Models.Shared;

   namespace Kunigo.Own;

   /// <summary>分店：列出來的一間</summary>
   public class OwnShop
   {
       public int id { get; set; }

       public string name { get; set; } = "";
   }

   /// <summary>分店頁：讓人員看有哪些分店</summary>
   public class OwnShopController(OwnShopService sev) : BaseController
   {
       public IActionResult Index() => View(sev.LoadShops());
   }

   /// <summary>分店交接：把分店交給畫面</summary>
   public class OwnShopService(OwnShopLogic logic)
   {
       public List<OwnShop> LoadShops() => logic.OpenShops();
   }

   /// <summary>分店邏輯：拿出每一間分店</summary>
   public class OwnShopLogic(OwnShopStore store)
   {
       public List<OwnShop> OpenShops() => store.QueryShopItems();
   }

   /// <summary>分店資料：讀 shop.vw_shop</summary>
   public class OwnShopStore(SharedDbContext shared)
   {
       public List<OwnShop> QueryShopItems() =>
           [.. shared.Database.SqlQuery<OwnShop>($"SELECT id, name FROM shop.vw_shop ORDER BY id")];
   }
   ```

3. 新增 `src/Kunigo/Own/Views/OwnShop/Index.cshtml`：

   ```cshtml
   @model List<Kunigo.Own.OwnShop>
   @{
       Layout = "_Layout";
       ViewData["Title"] = "分店";
   }

   <div class="container py-3">
       <table class="table">
           <thead>
               <tr><th scope="col">編號</th><th scope="col">名稱</th></tr>
           </thead>
           <tbody>
               @foreach (var shop in Model)
               {
                   <tr><td>@shop.id</td><td>@shop.name</td></tr>
               }
           </tbody>
       </table>
   </div>
   ```

4. 照「從原始碼建」的第 3 步建好，再照「更新」換上去；版本一樣也照做。

5. 用管理員登入，打開「管理」的「目錄管理」，在「工作」那一列按「＋ 畫面」，打「分店」按 Enter；右邊的「網址」填 `OwnShop/Index`、「權限 ID」填 `own-shop`，再打開「顯示」。左邊的功能選單就有「分店」。

6. 別的人也要用：在同一頁的「授權角色」加上他的角色。

## 從原始碼建

改了原始碼、加了自己的畫面才需要。先裝 git 和 .NET SDK 10（https://dotnet.microsoft.com/download/dotnet/10.0 ）。建的時候用到的東西都在下面的檔裡，不會連到網路上拿。

1. 下載原始碼；要放在叫 `public` 的資料夾：

   ```
   git clone https://github.com/RuanLuojie/Kunigo.git Kunigo-source/public
   cd Kunigo-source/public
   ```

   之後換新版：在這個資料夾執行 `git pull`。

2. 在 https://github.com/RuanLuojie/Kunigo/releases 下載同一版的 `Kunigo-<版本>-build.tar.gz`，放進這個資料夾解開。裡面是搜尋用的模型和建程式用的套件：

   ```
   tar -xzf Kunigo-0.1.0-build.tar.gz
   ```

3. 建：

   ```
   dotnet run --project tools/Release
   ```

   做出來的是 `out/release/Kunigo/Kunigo-<版本>.tar.gz`，跟發布頁下載的一樣用。

改了資料庫的結構，重新產生程式裡的模型；後面填裝好的 Kunigo 的站台設定檔：

```
dotnet run --project tools/BuildModels -- /home/me/Kunigo/settings/Kunigo/settings.json
```

## 產品

原始碼的 `products` 裡，一個產品一個資料夾，各有一份說明。

| 產品 | 做什麼 |
|---|---|
| Kunigo | 站台 |
| Kunigo.MailJob | 寄信 |
| Kunigo.EdgeJob | 把防火牆、黑名單、公司信箱放上 Cloudflare |
| Kunigo.Relay | 連接 Cloudflare 時，從 Cloudflare 回到自己站台的那一頁 |

## 授權

Kunigo 是 AGPL-3.0，全文在 `LICENSE`；一起附的別人的東西和它們的授權寫在 `NOTICE`。

搜尋用的模型照 Gemma 的使用條款提供，用 Kunigo 的人也要照它的使用限制；條款和限制的全文在 `bin/Kunigo/Vector`（原始碼在 `src/Kunigo/Vector`）的 `GEMMA_TERMS.md`、`GEMMA_PROHIBITED_USE.md`。
