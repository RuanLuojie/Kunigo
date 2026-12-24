# Release

把 Kunigo 建成給別人的那一包。架站的人從 GitHub 的發布頁下載，照裡面的 `README.md` 裝、更新。

1. 在 `database/Postgres/version.sql` 換成新的版本號。
2. 在 `products/Kunigo/CHANGELOG.md` 最上面加這一版：改了什麼，和換了之後架站的人要自己做什麼。
3. 改過資料表的：把改表的 SQL 寫成 `database/Postgres/databases/<庫>/updates/<版本>.sql`，照同一格 `updates.sql` 上面的寫法加進去。建資料庫用的表檔也改成新的樣子。
4. 執行：

   ```
   dotnet run --project tools/Release
   ```

5. 做出來的兩個檔在 `out/release/Kunigo`，都附在 GitHub 這一版的發布頁，發布頁的字照 `CHANGELOG.md` 這一版寫：
   - `Kunigo-<版本>.tar.gz`：裝、更新用的
   - `Kunigo-<版本>-build.tar.gz`：從原始碼建的人用的模型和套件

少寫了哪個套件的授權、兩處的版本號不一樣，會停下來寫出原因。
