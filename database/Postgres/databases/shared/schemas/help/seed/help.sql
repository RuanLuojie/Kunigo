-- 使用說明：Kunigo 帶的每一篇文章；再跑一次整份換成這一版的，架站的人自己加的不動
DELETE FROM help.help WHERE is_builtin;

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('group', 'start', NULL, NULL, '開始使用', NULL, NULL, NULL, 1, true),
	('group', 'screen', NULL, NULL, '畫面', NULL, NULL, NULL, 2, true),
	('group', 'account', NULL, NULL, '帳號安全', NULL, NULL, NULL, 3, true),
	('group', 'mine', NULL, NULL, '個人', NULL, NULL, NULL, 4, true),
	('group', 'work', NULL, NULL, '工作', NULL, NULL, NULL, 5, true),
	('group', 'manage', NULL, NULL, '管理', NULL, NULL, NULL, 6, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'login', 'start', NULL, '登入', '用公司信箱和密碼進 Kunigo。登入後看得到哪些功能，照你的角色自動套用。', NULL, NULL, 1, true),
	('section', 'login.sign-in', 'login', NULL, '登入', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'login.sign-in', NULL, NULL, NULL, ARRAY['打開 Kunigo 的網址，畫面是「登入 Kunigo」', '填「公司信箱」和「密碼」，密碼至少 6 碼', '按「登入」'], NULL, 1, true),
	('section', 'login.after', 'login', NULL, '登入之後', NULL, NULL, NULL, 2, true),
	('p', NULL, 'login.after', NULL, NULL, '這台裝置在這個網路加入過你的帳號，直接進站台；還沒加入過、換了網路，或加入後被撤銷了，會進到「加入這台裝置」，照「加入新裝置」那一篇做。', NULL, NULL, 1, true),
	('p', NULL, 'login.after', NULL, NULL, '每一個瀏覽器算一台裝置。換一個瀏覽器、用無痕視窗、清掉瀏覽器的資料（Cookie），都要重新加入。', NULL, NULL, 2, true),
	('p', NULL, 'login.after', NULL, NULL, '進站台後轉到登入前要去的那一頁；沒有的話轉到左邊選單第一個能用的頁。選單一頁都沒有時，畫面寫「目前沒有可用功能」，個人面板的我的裝置、登出照常能用。', NULL, NULL, 3, true),
	('section', 'login.messages', 'login', NULL, '訊息說明', NULL, NULL, NULL, 3, true),
	('table', NULL, 'login.messages', NULL, NULL, NULL, ARRAY['顯示文字', '原因', '處理方式', '信箱或密碼不正確；從沒登入過的裝置後面多「這台裝置還可以再試 <次數> 次」', '公司信箱或密碼打錯', '確認信箱、密碼再試一次', '此帳號近期有多次登入失敗，<多久>內只接受登入過的裝置', '從沒登入過的裝置打錯太多次密碼，次數和多久照防火牆的規則', '改用登入過的裝置，或過了那段時間再試', '這個帳號暫時不能登入，請稍後再試', '帳號、信箱或信箱的網域在黑名單上', '稍後再試；一直這樣就聯絡管理員'], 3, 1, true),
	('section', 'login.sign-out', 'login', NULL, '重新登入的時機', NULL, NULL, NULL, 4, true),
	('p', NULL, 'login.sign-out', NULL, NULL, '發生下面任何一件事，這台裝置就登出，要重新登入：', NULL, NULL, 1, true),
	('list', NULL, 'login.sign-out', NULL, NULL, NULL, ARRAY['按個人面板的「登出」', '關掉瀏覽器', '閒置超過設定的時間（預設 60 分鐘）', '換了網路（例：從家裡的網路換到手機網路）', '密碼換了', '帳號被停用', '有人按了「登出所有裝置」'], NULL, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'join', 'start', NULL, '加入新裝置', '新裝置第一次登入，要先加入你的帳號才進得去。這樣密碼被偷了，別人也不能從他自己的裝置登入。', NULL, NULL, 2, true),
	('section', 'join.approve', 'join', NULL, '用已經登入的裝置核准', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'join.approve', NULL, NULL, NULL, ARRAY['在新裝置登入，畫面顯示一個數字和「等你核准」；新裝置每 5 秒重看一次', '在已經登入的裝置按右上角你的名字，打開個人面板', '按「有一台裝置等你核准」旁邊的「核准」，跳出「核准這台裝置？」，看裝置、地點、時間、位址對不對', '從三個數字裡選出新裝置上的那一個', '選對了，新裝置自動進站台'], NULL, 1, true),
	('note', NULL, 'join.approve', NULL, NULL, '不是你在登入的，按「不是我」拒絕，那台裝置就進不來，它的 IP 也會一直擋，要放行請管理員在「黑名單」解除；跟你登入著的裝置同一個網路的不擋。', NULL, NULL, 2, true),
	('section', 'join.code', 'join', NULL, '第一台裝置：用設定連結', NULL, NULL, NULL, 2, true),
	('p', NULL, 'join.code', NULL, NULL, '還沒有任何登入著的裝置時，沒有裝置可以核准，改用管理員給的設定連結。', NULL, NULL, 1, true),
	('steps', NULL, 'join.code', NULL, NULL, NULL, ARRAY['請管理員在人員面板按「發設定連結」，把連結交給你', '用要加入的這台裝置打開連結', '輸入新密碼兩次，按「設定並進入」；這台裝置同時加入，直接進站台'], NULL, 2, true),
	('note', NULL, 'join.code', NULL, NULL, '一條設定連結只能用一次，過期就不能用。設好之後，其他已經登入的裝置要用新密碼重新登入。', NULL, NULL, 3, true),
	('section', 'join.messages', 'join', NULL, '訊息說明', NULL, NULL, NULL, 3, true),
	('table', NULL, 'join.messages', NULL, NULL, NULL, ARRAY['顯示文字', '原因', '處理方式', '這次的核准已取消，請重新登入', '核准時選錯數字', '在新裝置重新登入，再核准一次', '這條連結不能用了：已經用過、過期或重發了，請找管理員重發一條', '設定連結用過、過期，或管理員發了新的', '找管理員重發一條', '這組密碼太多人用，很容易被猜到，換一組', '這組密碼在最常見的 10 萬個密碼裡，大小寫不同也算', '換一組', '已撤銷這台裝置', '這台裝置被撤銷或被拒絕', '如果你沒有加入過這台裝置，代表密碼可能已經外洩，請聯絡規定人員'], 3, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'menu', 'screen', NULL, '功能選單', '左邊的功能選單列出你的角色可用功能，照管理員排的順序。', NULL, NULL, 1, true),
	('section', 'menu.open', 'menu', NULL, '打開一個功能', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'menu.open', NULL, NULL, NULL, ARRAY['在左邊選單找到功能；功能照區段排，每個區段上面一行小標題', '點那一列，右邊打開那一頁'], NULL, 1, true),
	('section', 'menu.sub', 'menu', NULL, '有下一層的功能', NULL, NULL, NULL, 2, true),
	('p', NULL, 'menu.sub', NULL, NULL, '名稱右邊有箭頭的功能底下還有下一層。點一下在原地往下展開，下一層縮排、左邊一條直線；再點一下收回。', NULL, NULL, 1, true),
	('section', 'menu.fold', 'menu', NULL, '收起選單', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'menu.fold', NULL, NULL, NULL, ARRAY['按左下角的開關，選單收成只剩圖示的窄欄', '收起時滑鼠移到窄欄上，選單蓋在畫面上展開；移開就收回', '再按一次開關，固定展開'], NULL, 1, true),
	('table', NULL, 'menu.fold', NULL, NULL, NULL, ARRAY['按鍵', '功能說明', 'Ctrl B', '收起或展開選單'], 2, 2, true),
	('section', 'menu.phone', 'menu', NULL, '手機', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'menu.phone', NULL, NULL, NULL, ARRAY['按最上面一列左邊的選單鈕，從左邊拉出整個選單', '點一個功能，選單關掉、打開那一頁', '不打開功能就按右上角的叉叉關掉'], NULL, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'list', 'screen', NULL, '清單', '列資料的頁（例：案件、客戶、人員）操作都一樣：上面查詢，下面清單，一筆的內容開在右邊的面板。你能用的按鈕才會出現。', NULL, NULL, 2, true),
	('section', 'list.query', 'list', NULL, '查詢', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'list.query', NULL, NULL, NULL, ARRAY['在上面那一塊的格子打字，或從下拉選單選一項；清單馬上照條件查，沒有「查詢」按鈕', '要用其他欄位查，按右上的「更多條件」，其他查詢項目就出現；再按收起', '按「清除條件」，每個查詢項目清空'], NULL, 1, true),
	('section', 'list.rows', 'list', NULL, '看清單', NULL, NULL, NULL, 2, true),
	('table', NULL, 'list.rows', NULL, NULL, NULL, ARRAY['顯示文字', '功能說明', '「第 1 到 10 筆，共 22 筆」', '這一頁是第幾筆到第幾筆、查到幾筆', '「每頁」', '一頁列幾筆', '欄名', '按了照那一欄排序，欄名後面寫 ↑ 或 ↓；再按一次反過來排', '資料表底下的頁碼', '換頁；左右箭頭是上一頁、下一頁', '「修改」或「查看」', '在右邊的面板打開那一筆；「查看」只能看'], 2, 1, true),
	('p', NULL, 'list.rows', NULL, NULL, '沒有值的格子寫「—」。畫面窄到欄位放不下時，後面的欄位自己藏起來，畫面變寬就回來。', NULL, NULL, 2, true),
	('section', 'list.edit', 'list', NULL, '新增、修改', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'list.edit', NULL, NULL, NULL, ARRAY['按「新增」，或某一列的「修改」；表單開在右邊的面板，左邊的清單還看得到', '名稱後面有「*」的欄位要填', '按面板右上的「儲存」；面板收起，清單換到那一筆所在的那一頁，那一筆有底色', '不存就按「取消」'], NULL, 1, true),
	('note', NULL, 'list.edit', NULL, NULL, '面板收起時改過還沒存的內容會留著：下次打開同一筆，表單最上面寫「這是上次沒存的內容」，按「還原」回到原本的值。', NULL, NULL, 2, true),
	('section', 'list.compare', 'list', NULL, '對照和帶入', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'list.compare', NULL, NULL, NULL, ARRAY['面板最上面的「對照」選另一筆，可以打字找', '那一筆每個欄位的值排在表單同一個欄位的旁邊', '按「帶入」，表單裡還空著的欄位填成對照那一筆的值，已經填的不動；每一筆各自不同的欄位（例：姓名、信箱）不帶', '帶錯了按最上面那一列的「復原」'], NULL, 1, true),
	('section', 'list.many', 'list', NULL, '一次改很多筆', NULL, NULL, NULL, 5, true),
	('steps', NULL, 'list.many', NULL, NULL, NULL, ARRAY['勾清單每一列最前面的格子；表頭的格子是這一頁全選', '清單名稱旁邊出現「一次改這 N 筆」，按下去', '面板最上面列出勾的是哪幾筆；要改哪個欄位就填哪個，寫「不改」的欄位每一筆都維持原本的值', '按「改這 N 筆」；清單上面寫「已修改 N 筆」，旁邊「復原」可以改回來'], NULL, 1, true),
	('section', 'list.tools', 'list', NULL, '工具', NULL, NULL, NULL, 6, true),
	('table', NULL, 'list.tools', NULL, NULL, NULL, ARRAY['「工具」選單', '功能說明', '「欄位…」', '勾選是顯示或隱藏，拖曳改順序，「凍結」是左右滑動時固定在左邊；最上面是「凍結標題列」和「全部欄寬」（「自動調整」「平均分配」）；「最後修改人員」「最後修改時間」平常不顯示，要看在這裡勾', '「匯出」', '把查出來的每一筆存成 CSV 檔，欄位和順序照畫面上顯示的', '「紀錄…」', '在面板列出這一頁的紀錄：時間、誰做的、做了什麼、哪一筆、哪些欄位從什麼值改成什麼值；可以照人、照那一筆的名稱找'], 2, 1, true),
	('p', NULL, 'list.tools', NULL, NULL, '打開一筆時，面板裡的「紀錄」列的是那一筆自己的紀錄。', NULL, NULL, 2, true),
	('section', 'list.failed', 'list', NULL, '無法儲存的原因', NULL, NULL, NULL, 7, true),
	('p', NULL, 'list.failed', NULL, NULL, '面板最上面那一列寫原因，填的值都留著；改好再按「儲存」。沒填的必填欄位標紅框，最上面寫「要填：」和每一個沒填的欄位名稱。', NULL, NULL, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'find', 'screen', NULL, '快速搜尋', '不用在選單裡一層層找，打功能名稱裡的字就打開那一頁。', NULL, NULL, 3, true),
	('section', 'find.open', 'find', NULL, '打開搜尋框', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'find.open', NULL, NULL, NULL, ARRAY['按選單最上面的「快速搜尋…」，或按 Ctrl K', '畫面中間打開搜尋框，游標已經在框裡'], NULL, 1, true),
	('section', 'find.recent', 'find', NULL, '最近造訪', NULL, NULL, NULL, 2, true),
	('p', NULL, 'find.recent', NULL, NULL, '還沒打字時，列出你在這台裝置最近打開的 5 頁，新的在上面；只列你現在還能用的。', NULL, NULL, 1, true),
	('section', 'find.search', 'find', NULL, '搜尋', NULL, NULL, NULL, 3, true),
	('p', NULL, 'find.search', NULL, NULL, '打功能名稱裡的字，列出名稱有那個字的功能；每一列寫功能名稱和它的上一層，例：「監控台 — 管理」。一個都沒有時寫「找不到「<打的字>」」。', NULL, NULL, 1, true),
	('section', 'find.keys', 'find', NULL, '鍵盤', NULL, NULL, NULL, 4, true),
	('table', NULL, 'find.keys', NULL, NULL, NULL, ARRAY['按鍵', '功能說明', 'Ctrl K', '打開搜尋框', '↑ ↓', '移動選到的那一列', 'Enter', '打開選到的那一頁', 'Esc', '關掉搜尋框'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'panel', 'screen', NULL, '個人面板', '右上角的個人鈕打開個人面板，看你的角色，管理你的裝置，找到支援和使用說明，登出。', NULL, NULL, 4, true),
	('section', 'panel.open', 'panel', NULL, '打開個人面板', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'panel.open', NULL, NULL, NULL, ARRAY['按右上角的頭像和名字（手機只有頭像）', '在鈕下面打開個人面板；點外面或按 Esc 收起'], NULL, 1, true),
	('section', 'panel.items', 'panel', NULL, '面板內容', NULL, NULL, NULL, 2, true),
	('table', NULL, 'panel.items', NULL, NULL, NULL, ARRAY['一列', '功能說明', '姓名和角色', '你的角色；幾個角色用「、」接，沒有角色寫「未指派角色」', '有一台裝置等你核准', '有新裝置在等你核准時才有，按「核准」', '我的裝置', '打開「我的裝置」，右邊寫登入著幾台', '支援', 'Kunigo 是誰做的、有問題找誰', '使用說明', '打開這份文件', '登出', '這台裝置登出，回登入頁'], 2, 1, true),
	('section', 'panel.role', 'panel', NULL, '角色', NULL, NULL, NULL, 3, true),
	('p', NULL, 'panel.role', NULL, NULL, '角色由管理員指派，決定你在左邊選單看得到哪些功能；你在這裡只能看，不能改。', NULL, NULL, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'devices', 'account', NULL, '我的裝置', '看哪些裝置用你的帳號登入著，把不認得的踢掉。', NULL, NULL, 1, true),
	('section', 'devices.open', 'devices', NULL, '打開我的裝置', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'devices.open', NULL, NULL, NULL, ARRAY['按右上角你的名字，打開個人面板', '按「我的裝置」，畫面中間打開「我的裝置」'], NULL, 1, true),
	('section', 'devices.list', 'devices', NULL, '列表', NULL, NULL, NULL, 2, true),
	('p', NULL, 'devices.list', NULL, NULL, '每一台寫裝置名稱、加入時間、IP、地點。正在用的這一台標「此裝置」，剛加入的標「剛加入」。', NULL, NULL, 1, true),
	('section', 'devices.revoke', 'devices', NULL, '撤銷一台', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'devices.revoke', NULL, NULL, NULL, ARRAY['找到不認得的那一台', '按那一列右邊的撤銷鈕', '那台裝置馬上登出；它再打開站台，會看到「已撤銷這台裝置」，用密碼再登入要重新核准'], NULL, 1, true),
	('section', 'devices.approve', 'devices', NULL, '核准新裝置', NULL, NULL, NULL, 4, true),
	('p', NULL, 'devices.approve', NULL, NULL, '有新裝置在等核准時，個人面板最上面多一列「有一台裝置等你核准」。怎麼核准見「加入新裝置」那一篇。', NULL, NULL, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'signout-all', 'account', NULL, '登出所有裝置', '收到不是你自己登入的安全信時，一鍵把每一台裝置都登出。', NULL, NULL, 2, true),
	('section', 'signout-all.steps', 'signout-all', NULL, '登出所有裝置', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'signout-all.steps', NULL, NULL, NULL, ARRAY['在安全信裡按「不是我，登出所有裝置」', '打開的頁只有一顆「登出所有裝置」按鈕，按下去', '畫面顯示「已登出所有裝置」，你會再收到一封「已登出所有裝置」的信'], NULL, 1, true),
	('section', 'signout-all.next', 'signout-all', NULL, '登出之後', NULL, NULL, NULL, 2, true),
	('p', NULL, 'signout-all.next', NULL, NULL, '密碼可能已經外洩，請聯絡規定人員更換密碼。換好之後重新登入，每一台裝置都要重新加入。', NULL, NULL, 1, true),
	('p', NULL, 'signout-all.next', NULL, NULL, '那封信是「有新裝置打開您的保險箱」時，把存在保險箱裡的密碼也到各個網站換掉。', NULL, NULL, 2, true),
	('note', NULL, 'signout-all.next', NULL, NULL, '信箱的預覽連結不會觸發登出，一定要按按鈕才會登出。同一個連結再按一次，照樣顯示已登出，不會再寄信。', NULL, NULL, 3, true),
	('section', 'signout-all.messages', 'signout-all', NULL, '訊息說明', NULL, NULL, NULL, 3, true),
	('table', NULL, 'signout-all.messages', NULL, NULL, NULL, ARRAY['顯示文字', '原因', '處理方式', '這個連結無法使用，可能已經用過或過期了', '連結不對或過期', '聯絡規定人員'], 3, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'mailbox-back', 'account', NULL, '本人信箱被換掉', '收到「您的本人信箱已更換」或「您的設定連結寄到新的信箱」，又不是你請管理員換的，按一下就換回來。', NULL, NULL, 3, true),
	('section', 'mailbox-back.steps', 'mailbox-back', NULL, '換回原本的信箱', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'mailbox-back.steps', NULL, NULL, NULL, ARRAY['在信裡按「不是我，換回原本的信箱」', '打開的頁只有一顆「換回原本的信箱」按鈕，按下去', '畫面顯示「已換回原本的信箱」'], NULL, 1, true),
	('note', NULL, 'mailbox-back.steps', NULL, NULL, '換掉後 7 天內有效，只能用一次。過了 7 天，請管理員改回來。', NULL, NULL, 2, true),
	('section', 'mailbox-back.next', 'mailbox-back', NULL, '換回之後', NULL, NULL, NULL, 2, true),
	('p', NULL, 'mailbox-back.next', NULL, NULL, '還沒用過的設定連結不能再用；換了信箱之後才加入的裝置都登出，再登入要重新核准。每一位管理員都會收到信，知道是誰換的。', NULL, NULL, 1, true),
	('p', NULL, 'mailbox-back.next', NULL, NULL, '密碼不能用時，請管理員發一條設定連結。', NULL, NULL, 2, true),
	('section', 'mailbox-back.messages', 'mailbox-back', NULL, '訊息說明', NULL, NULL, NULL, 3, true),
	('table', NULL, 'mailbox-back.messages', NULL, NULL, NULL, ARRAY['顯示文字', '原因', '處理方式', '這個連結無法使用，可能已經用過或過期了', '已經換回來了，或超過 7 天', '請管理員看你的本人信箱對不對'], 3, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'webmail', 'mine', 'personal-webmail', 'WebMail', '在站台上收、寄你公司信箱的信；每個人只看得到自己的信。寄到公司信箱的信，同時也轉一份到你的本人信箱。', NULL, NULL, 1, true),
	('section', 'webmail.open', 'webmail', NULL, '打開 WebMail', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'webmail.open', NULL, NULL, NULL, ARRAY['左邊選單「個人」裡按「WebMail」', '左邊是信件匣，中間是現在這個信件匣的信，右邊是點開的那一封', '手機一次看一欄：先是清單，點一封信換成那一封，按左上角的「返回」回清單'], NULL, 1, true),
	('p', NULL, 'webmail.open', NULL, NULL, '選單「WebMail」右邊的數字是收件匣還沒讀的信有幾封。', NULL, NULL, 2, true),
	('section', 'webmail.read', 'webmail', NULL, '看信、回信', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'webmail.read', NULL, NULL, NULL, ARRAY['在中間點一封信，右邊打開它；還沒讀的變成已讀', '有附件時，主旨下面一個附件一顆按鈕，按了下載', '按「回覆」只回給寄件者；「全部回覆」連其他收件者、副本一起回；「轉寄」把這封信和它的附件寄給別人'], NULL, 1, true),
	('section', 'webmail.find', 'webmail', NULL, '找信', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'webmail.find', NULL, NULL, NULL, ARRAY['在清單最上面的搜尋框打對方的名字、信箱、主旨或內文的字', '要連其他信件匣一起找，按框裡右邊的「目前信件匣」，選「所有信件匣」', '只看還沒讀的按「未讀取」；只看有旗標、有附件或某一種分類的，按「篩選」選一個；按「全部」回來', '按「依日期」換成照「寄件者」或「主旨」排；旁邊的「最新」按了反過來排'], NULL, 1, true),
	('section', 'webmail.sort', 'webmail', NULL, '整理一封信', NULL, NULL, NULL, 4, true),
	('table', NULL, 'webmail.sort', NULL, NULL, NULL, ARRAY['按鈕', '功能說明', '「旗標」', '加上旗標，再按一次拿掉', '「刪除」', '信到「刪除的郵件」；在「刪除的郵件」裡再按，選「永久刪除，不能復原」，這封信就不再出現', '「⋯」的「標成未讀取」「標成已讀取」', '換成還沒讀，或已經讀了', '「⋯」的「垃圾郵件」', '信到「垃圾郵件」；在那裡按「不是垃圾郵件」，信回收件匣', '「⋯」的「移動到」', '選一個信件匣或自己開的資料夾', '「⋯」的「分類」', '加上顏色，可以選好幾個；再按一次拿掉'], 2, 1, true),
	('p', NULL, 'webmail.sort', NULL, NULL, '一次把整個信件匣標成讀過：按信件匣名稱右邊的「⋯」，選「全部標成已讀取」。', NULL, NULL, 2, true),
	('section', 'webmail.state', 'webmail', NULL, '寄送狀態', NULL, NULL, NULL, 5, true),
	('p', NULL, 'webmail.state', NULL, NULL, '在「寄件備份」點那一封，主旨下面寫著狀態。', NULL, NULL, 1, true),
	('table', NULL, 'webmail.state', NULL, NULL, NULL, ARRAY['狀態', '意思', '排著、寄出中', '等著寄，或正在寄', '已寄出', '寄件服務收下了', '被拒：原因', '沒寄出，後面是原因；信箱打錯就改好再寄一封，其他原因找管理員', '不確定', '不知道對方收到了沒，先問對方，再決定要不要重寄'], 2, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'webmail-write', 'webmail', 'personal-webmail', '寫信', '寫一封信，放圖片、附加檔案，寄出去；寫到一半離開會自己存成草稿。', NULL, NULL, 1, true),
	('section', 'webmail-write.send', 'webmail-write', NULL, '寄一封信', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'webmail-write.send', NULL, NULL, NULL, ARRAY['按左上的「寫信」', '在「收件者」打名字或信箱，底下列出公司的人和往來過的信箱，按一個就帶進去；好幾個用逗號分開', '要給別人一份，填「副本」；不想讓其他人看到的，填「密件副本」', '填「主旨」，在底下寫內文', '按「寄出」；畫面換到「寄件備份」，右邊是剛寄的那一封'], NULL, 1, true),
	('section', 'webmail-write.format', 'webmail-write', NULL, '文字和圖片', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'webmail-write.format', NULL, NULL, NULL, ARRAY['選一段字，按上面那一列的按鈕換樣子：粗體、斜體、底線、字的大小、字的顏色、項目符號、編號', '要放連結：選一段字，按「連結」，打網址，按「套用」', '要放圖片：按「圖片」選檔案，或直接貼上、拖進來', '點一張圖片，上面可以選「小」「中」「大」「原始大小」，選「單獨一行」或「字在右邊」，或「移除圖片」'], NULL, 1, true),
	('section', 'webmail-write.file', 'webmail-write', NULL, '附加檔案', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'webmail-write.file', NULL, NULL, NULL, ARRAY['按「附加檔案」，選一個或好幾個檔', '不要的，按檔名右邊的「移除」'], NULL, 1, true),
	('section', 'webmail-write.draft', 'webmail-write', NULL, '草稿', NULL, NULL, NULL, 4, true),
	('p', NULL, 'webmail-write.draft', NULL, NULL, '打字停一秒就自己存，上面寫「已存到草稿」。離開之後要接著寫：到「草稿」點那一封。不要了按「捨棄」，草稿就刪掉。', NULL, NULL, 1, true),
	('section', 'webmail-write.failed', 'webmail-write', NULL, '寄送失敗', NULL, NULL, NULL, 5, true),
	('p', NULL, 'webmail-write.failed', NULL, NULL, '「寄出」那一列下面寫原因，填的都留著；改好再按「寄出」。', NULL, NULL, 1, true),
	('table', NULL, 'webmail-write.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '要填收件者', '填一個以上的收件者', '收件者要是信箱（例：name@example.com），好幾個用逗號分開', '把打錯的信箱改好；「副本」「密件副本」也一樣', '要填主旨', '填主旨', '要填內文', '寫內文，或放一張圖片', '附件合計最多 20MB', '拿掉幾個檔，或分成兩封寄', '圖片一張最多 1MB', '把圖片縮小，或改用「附加檔案」'], 2, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'webmail-folder', 'webmail', 'personal-webmail', '資料夾', '開自己的資料夾，把信分開放。', NULL, NULL, 2, true),
	('section', 'webmail-folder.add', 'webmail-folder', NULL, '開資料夾', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'webmail-folder.add', NULL, NULL, NULL, ARRAY['在左邊「垃圾郵件」下面的「新增資料夾」打名稱，按 Enter', '要開在另一個資料夾底下：按那個資料夾右邊的「⋯」，選「新增子資料夾」，打名稱，按 Enter'], NULL, 1, true),
	('section', 'webmail-folder.move', 'webmail-folder', NULL, '把信放進去', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'webmail-folder.move', NULL, NULL, NULL, ARRAY['點開那封信，按右上的「⋯」', '在「移動到」底下選資料夾'], NULL, 1, true),
	('p', NULL, 'webmail-folder.move', NULL, NULL, '要讓信自己進資料夾，用規則：見「簽名和規則」那一篇。', NULL, NULL, 2, true),
	('section', 'webmail-folder.change', 'webmail-folder', NULL, '改名、刪除', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'webmail-folder.change', NULL, NULL, NULL, ARRAY['按資料夾右邊的「⋯」', '選「重新命名」：名稱帶進「新增資料夾」那一格，改好按 Enter', '選「刪除」：裡面的信到「刪除的郵件」；它的子資料夾、把信移到這裡的規則一起刪掉'], NULL, 1, true),
	('section', 'webmail-folder.failed', 'webmail-folder', NULL, '無法建立的原因', NULL, NULL, NULL, 4, true),
	('table', NULL, 'webmail-folder.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '名稱要 1–50 個字', '打 1 到 50 個字', '已經有這個資料夾', '換一個名稱'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'webmail-settings', 'webmail', 'personal-webmail', '簽名和規則', '寫信時自己帶上簽名；收到的信照規則自己分類。', NULL, NULL, 3, true),
	('section', 'webmail-settings.sign', 'webmail-settings', NULL, '設定簽名', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'webmail-settings.sign', NULL, NULL, NULL, ARRAY['按「寫信」右邊的齒輪（「WebMail 設定」）', '在「簽名」分頁寫簽名，可以換字的樣子、放圖片', '按「儲存」，旁邊寫「已儲存」'], NULL, 1, true),
	('p', NULL, 'webmail-settings.sign', NULL, NULL, '之後按「寫信」「回覆」「全部回覆」「轉寄」，內文都帶著簽名。簽名最多 1,000 個字，圖片不算。', NULL, NULL, 2, true),
	('section', 'webmail-settings.rule', 'webmail-settings', NULL, '新增規則', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'webmail-settings.rule', NULL, NULL, NULL, ARRAY['在「WebMail 設定」按「規則」分頁，再按「新增規則」', '「條件」填一個以上：寄件者、收件者或副本、主旨、內文、不包含的文字、有附件；填了的全部符合才算', '「動作」勾一個以上：「移到資料夾」「標成已讀取」「加旗標」「加分類」「刪除」', '現在就有的信也要照做，勾「同時套用到現在符合的 N 封信」', '按「建立」'], NULL, 1, true),
	('p', NULL, 'webmail-settings.rule', NULL, NULL, '也可以從一封信開始：點開那封信，按「⋯」，選「用寄件者建立規則」，寄件者已經填好。', NULL, NULL, 2, true),
	('section', 'webmail-settings.order', 'webmail-settings', NULL, '規則的執行方式', NULL, NULL, NULL, 3, true),
	('p', NULL, 'webmail-settings.order', NULL, NULL, '信進收件匣時，照清單的順序一條一條比，符合的都做。要改按那一條的「編輯」，不要了按「刪除」。', NULL, NULL, 1, true),
	('section', 'webmail-settings.failed', 'webmail-settings', NULL, '無法建立的原因', NULL, NULL, NULL, 4, true),
	('table', NULL, 'webmail-settings.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '至少填一個條件', '「條件」填一格', '至少勾一個動作', '「動作」勾一個', '要選資料夾', '勾了「移到資料夾」，旁邊要選一個', '要選分類', '勾了「加分類」，旁邊要選一種顏色', '每個條件最多 200 個字', '把那個條件寫短', '簽名最多 1,000 個字', '把簽名寫短'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'messenger', 'mine', 'personal-messenger', '通訊', '跟同事傳訊息：一對一，或好幾個人一個群組；跟自己的對話可以拿來記事情。', NULL, NULL, 2, true),
	('section', 'messenger.open', 'messenger', NULL, '打開通訊', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'messenger.open', NULL, NULL, NULL, ARRAY['左邊選單「個人」裡按「通訊」', '左邊是對話清單，第一列是跟自己的對話；中間是點開的那個對話，右邊是工具欄', '手機先看到清單，點一個對話打開它，按左上角的「回清單」回來'], NULL, 1, true),
	('section', 'messenger.start', 'messenger', NULL, '開始對話', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'messenger.start', NULL, NULL, NULL, ARRAY['按清單右上的「新訊息」（＋）', '勾一個同事，按「建立訊息」，打開跟他的對話', '勾兩個以上就是群組：可以填「群組名稱（選填）」，按「建立群組訊息」'], NULL, 1, true),
	('p', NULL, 'messenger.start', NULL, NULL, '群組最多 10 個人，自己算一個。也可以在「搜尋或開始對話」打同事的名字，點他就打開對話。', NULL, NULL, 2, true),
	('section', 'messenger.send', 'messenger', NULL, '傳訊息', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'messenger.send', NULL, NULL, NULL, ARRAY['在最下面的框打字；要換行按 Shift+Enter', '要傳檔案，按「附上檔案」（＋），或把檔案、截圖貼上、拖進來；合計最多 20MB', '按「送出」，或按 Enter（手機按「送出」）'], NULL, 1, true),
	('section', 'messenger.act', 'messenger', NULL, '訊息操作', NULL, NULL, NULL, 4, true),
	('p', NULL, 'messenger.act', NULL, NULL, '滑鼠移到那一則上（手機點一下），右邊出現「回覆」「轉發」「其他動作」（⋯）。', NULL, NULL, 1, true),
	('table', NULL, 'messenger.act', NULL, NULL, NULL, ARRAY['選單', '功能說明', '「回覆」', '接著那一則說，送出去時上面寫著你回的是哪一則', '「轉發」', '選一個對話，把那一則傳過去', '「釘選」', '那一則列在工具欄的「釘選」；再選「取消釘選」拿掉', '「複製文字」', '複製那一則的字', '「修改」', '改自己傳的字，改好按「儲存」', '「刪除」', '刪掉自己傳的；10 秒內按輸入框上面的「復原」就放回來'], 2, 2, true),
	('section', 'messenger.find', 'messenger', NULL, '找對話、找檔案', NULL, NULL, NULL, 5, true),
	('steps', NULL, 'messenger.find', NULL, NULL, NULL, ARRAY['在「搜尋或開始對話」打名字，或訊息裡的字', '只看一對一或只看群組：按清單上面的「工具」（⋯），選「個人」或「群組」', '找這個對話傳過的檔案：按工具欄的「文件」，在最上面打字；圖片打裡面有什麼就找得到（例：門禁卡），文件打檔名', '點找到的那一個，對話捲到那一則'], NULL, 1, true),
	('section', 'messenger.failed', 'messenger', NULL, '無法傳送的原因', NULL, NULL, NULL, 6, true),
	('table', NULL, 'messenger.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '檔案合計最多 20MB', '拿掉幾個檔，分成幾次傳', '連不上站台，等一下再試一次', '等網路恢復再按「送出」，打的字還在', '群組最多 10 個人（自己算一個）', '少勾幾個人'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'vault', 'messenger', 'personal-messenger', '保險箱', '把帳號、密碼鎖在通訊的工具欄裡；鑰匙和內容只在你的瀏覽器解開，站台只存加密後的內容。', NULL, NULL, 1, true),
	('section', 'vault.make', 'vault', NULL, '建立保險箱', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'vault.make', NULL, NULL, NULL, ARRAY['在「通訊」按右邊工具欄的「鑰匙」', '在「設定鑰匙」打一把至少 8 個字的鑰匙，在「再輸入一次」再打一次', '按「建立保險箱」'], NULL, 1, true),
	('note', NULL, 'vault.make', NULL, NULL, '鑰匙忘了就打不開保險箱，沒有人找得回來；管理員也沒辦法。', NULL, NULL, 2, true),
	('section', 'vault.open', 'vault', NULL, '打開、鎖上', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'vault.open', NULL, NULL, NULL, ARRAY['在「鑰匙」打你的鑰匙，按「打開保險箱」', '用完按工具欄右上的「鎖上」'], NULL, 1, true),
	('p', NULL, 'vault.open', NULL, NULL, '新的裝置第一次打開時，會寄一封「有新裝置打開您的保險箱」到你的公司信箱，寫哪一台、地點、IP、時間；不是你，照「登出所有裝置」那一篇做。', NULL, NULL, 2, true),
	('section', 'vault.add', 'vault', NULL, '存一組帳密', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'vault.add', NULL, NULL, NULL, ARRAY['按工具欄右上的「新增帳密」', '填「名稱」「網址」「帳號」「密碼」；只有名稱一定要填', '按「儲存」', '要改就點那一組的名稱；不要了，在同一個地方按「刪除」，10 秒內按「復原」就放回來'], NULL, 1, true),
	('section', 'vault.use', 'vault', NULL, '使用帳密', NULL, NULL, NULL, 4, true),
	('table', NULL, 'vault.use', NULL, NULL, NULL, ARRAY['按鈕', '功能說明', '「登入」', '在新分頁打開那一組的網址', '「複製帳號」「複製密碼」', '複製起來，貼到要登入的地方', '「傳到這個對話」', '把這一組傳給現在這個對話的人；對方看得到帳號，也按得到「複製帳號」「複製密碼」'], 2, 1, true),
	('section', 'vault.failed', 'vault', NULL, '訊息說明', NULL, NULL, NULL, 5, true),
	('table', NULL, 'vault.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '鑰匙不對，再試一次', '看大小寫、輸入法對不對，再打一次', '鑰匙至少 8 個字', '換一把長一點的', '兩次輸入的鑰匙不一樣', '兩格重打一樣的', '要填名稱', '填這一組的名稱'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'customer', 'work', 'work-pm-customer', '客戶', '登記客戶是誰、想做什麼、怎麼聯絡，再替他開案件。', NULL, NULL, 1, true),
	('section', 'customer.open', 'customer', NULL, '打開客戶', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'customer.open', NULL, NULL, NULL, ARRAY['左邊選單「工作」裡按「PM」，底下按「客戶」', '清單一列一個客戶，新的在上面'], NULL, 1, true),
	('section', 'customer.add', 'customer', NULL, '新增客戶', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'customer.add', NULL, NULL, NULL, ARRAY['按「新增」', '填「名稱」（公司或店的名稱），選「來源」，填「想做的項目」', '知道的再填「預算」「聯絡人」「電話」「信箱」「備註」；來源是「接案平台」時填「平台案件編號」', '按「儲存」'], NULL, 1, true),
	('p', NULL, 'customer.add', NULL, NULL, '「想做的項目」就是之後案件的名稱；「聯絡人」是客戶看樣品時先帶好的名字。', NULL, NULL, 2, true),
	('section', 'customer.kind', 'customer', NULL, 'PA 和 PPA', NULL, NULL, NULL, 3, true),
	('table', NULL, 'customer.kind', NULL, NULL, NULL, ARRAY['種類', '意思', 'PA', '合作兩次以上的客戶', 'PPA', '其他的都是，還不是長期合作的客戶'], 2, 1, true),
	('p', NULL, 'customer.kind', NULL, NULL, '系統照這個客戶的訂單有幾張自己算，不用選。', NULL, NULL, 2, true),
	('section', 'customer.case', 'customer', NULL, '開新案件', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'customer.case', NULL, NULL, NULL, ARRAY['按那個客戶的「修改」，再按面板最上面的「開新案件」', '看過說明，再按一次「開新案件」', '到「案件」就看得到，從「確認中」開始'], NULL, 1, true),
	('p', NULL, 'customer.case', NULL, NULL, '這個客戶有一張還沒變成訂單的案件時，沒有這顆按鈕；先把那一張做完或取消。', NULL, NULL, 2, true),
	('section', 'customer.delete', 'customer', NULL, '刪除客戶', NULL, NULL, NULL, 5, true),
	('steps', NULL, 'customer.delete', NULL, NULL, NULL, ARRAY['按那個客戶的「修改」，再按面板左下的「刪除」', '清單上面寫「已刪除」和名稱，10 秒內按旁邊的「復原」就放回來'], NULL, 1, true),
	('section', 'customer.failed', 'customer', NULL, '無法儲存的原因', NULL, NULL, NULL, 6, true),
	('table', NULL, 'customer.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '要填：名稱、來源、想做的項目', '把列出來的欄位填好', '名稱要 1–50 個字', '把名稱寫短', '想做的項目要 1–100 個字', '寫一句就好，細節寫在案件的「開發對話」', '已經有「山腳書店」這個客戶', '用原本那一個，或在名稱加上分店、地點'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'case', 'work', 'work-pm-case', '案件', '一個案件從跟客戶確認到成為訂單，都在這裡：跟開發的人對話，看樣品、需求和進度。', NULL, NULL, 2, true),
	('section', 'case.open', 'case', NULL, '打開案件', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'case.open', NULL, NULL, NULL, ARRAY['左邊選單「工作」裡按「PM」，底下按「案件」', '清單一列一個案件，最近有動靜的在上面', '按那一列的「查看」；面板上面一半是案件的資料，下面一半是分頁：「開發對話」「樣品」「需求」，開報價單的人還有「報價」'], NULL, 1, true),
	('p', NULL, 'case.open', NULL, NULL, '選單「案件」右邊的數字是有新訊息的案件有幾個；清單的「新訊息」寫那個案件有幾則。打開那個案件就算看過。', NULL, NULL, 2, true),
	('p', NULL, 'case.open', NULL, NULL, '面板中間的線可以拖，調上下兩塊的高度；按線中間的小按鈕，收起或打開下面那一塊。', NULL, NULL, 3, true),
	('section', 'case.talk', 'case', NULL, '開發對話', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'case.talk', NULL, NULL, NULL, ARRAY['按「開發對話」分頁', '在最下面的框打字，要給圖片、文件按「＋」', '按送出，或按 Enter；要換行按 Shift+Enter'], NULL, 1, true),
	('p', NULL, 'case.talk', NULL, NULL, '對方寫的自己出現，不用重新整理。客戶在樣品上寫的留言，這裡也會多一則。開發的人最新回的那一則，就是清單上的「開發進度」。', NULL, NULL, 2, true),
	('section', 'case.stage', 'case', NULL, '階段', NULL, NULL, NULL, 3, true),
	('table', NULL, 'case.stage', NULL, NULL, NULL, ARRAY['階段', '目前狀況', '確認中', '還在跟客戶確認要做什麼，還沒有樣品', '樣品好了', '開發的人放了樣品，還沒給客戶', '已給樣品', '客戶看得到樣品，還沒說可以', '客戶確認了', '客戶說樣品可以，等報價', '已報價', '報價單給了客戶，等他申請', '訂單', '客戶送出申請，合約也產生了', '已取消', '這張單不做了，內容都留著'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'sample', 'case', 'work-pm-case', '樣品', '開發的人把做好的畫面放上來，一次放的是同一版；公司的人在這裡打開、下載。', NULL, NULL, 1, true),
	('section', 'sample.put', 'sample', NULL, '放樣品', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'sample.put', NULL, NULL, NULL, ARRAY['打開案件，按「樣品」分頁', '在最下面的框貼上樣品的網址，或按「＋」加檔案；很多頁的，把整個資料夾壓成一個 ZIP', '按送出'], NULL, 1, true),
	('p', NULL, 'sample.put', NULL, NULL, '案件的階段變成「樣品好了」。放上來的客戶還看不到，要等業務給他。', NULL, NULL, 2, true),
	('section', 'sample.open', 'sample', NULL, '看樣品', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'sample.open', NULL, NULL, NULL, ARRAY['在「樣品」分頁找到那一版，新的在上面', '按「打開」在 Design 看；要檔案就按下載的圖示'], NULL, 1, true),
	('section', 'sample.again', 'sample', NULL, '客戶要求修改', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'sample.again', NULL, NULL, NULL, ARRAY['在「樣品」按「打開」，看客戶的留言', '改好之後再放一次，就是新的一版', '在 Design 把改好的留言按「標為已修改」'], NULL, 1, true),
	('p', NULL, 'sample.again', NULL, NULL, '案件的階段回到「樣品好了」。已經報價的案件要先退回，才能再放。', NULL, NULL, 2, true),
	('section', 'sample.failed', 'sample', NULL, '無法上傳的原因', NULL, NULL, NULL, 4, true),
	('table', NULL, 'sample.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '檔案合計最多 20MB', '拿掉不用的檔，或把圖縮小再壓一次', '連不上站台，等一下再試', '等網路恢復再按送出，加的檔案還在'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'confirm', 'case', 'work-pm-case.sample', '跟客戶確認', '把樣品給客戶看，等他說可以，再往下報價。', NULL, NULL, 2, true),
	('section', 'confirm.give', 'confirm', NULL, '給客戶看樣品', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'confirm.give', NULL, NULL, NULL, ARRAY['案件的階段是「樣品好了」時，按「查看」打開它', '按面板右上的「給客戶」，看過說明，再按一次「給客戶」', '畫面換到「樣品」分頁，按「客戶網址」右邊的「複製」，貼給客戶'], NULL, 1, true),
	('p', NULL, 'confirm.give', NULL, NULL, '階段變成「已給樣品」。之後有新的一版，再按一次「給客戶」，客戶用同一個網址就看得到。', NULL, NULL, 2, true),
	('section', 'confirm.link', 'confirm', NULL, '客戶網址', NULL, NULL, NULL, 2, true),
	('p', NULL, 'confirm.link', NULL, NULL, '拿到網址的人不用登入就看得到。不想再讓人看，按「停用」，那個網址就打不開；之後要再給客戶看，按「重新產生」，把新的網址傳給他。', NULL, NULL, 1, true),
	('section', 'confirm.agree', 'confirm', NULL, '客戶確認', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'confirm.agree', NULL, NULL, NULL, ARRAY['客戶自己在網址上按「確認這一版」，階段就變成「客戶確認了」，什麼都不用做', '客戶是在電話、LINE 說的：按面板右上的「客戶已確認」，再按一次「客戶已確認」'], NULL, 1, true),
	('section', 'confirm.back', 'confirm', NULL, '退回、取消', NULL, NULL, NULL, 4, true),
	('table', NULL, 'confirm.back', NULL, NULL, NULL, ARRAY['按鈕', '功能說明', '「退回上一階段」', '在面板右上；按錯了，或要重來時用。「確認中」「訂單」沒有這顆按鈕', '「取消這張單」', '在面板左下；客戶不做了用。對話、樣品、需求都留著，之後按「退回上一階段」可以接著做'], 2, 1, true),
	('p', NULL, 'confirm.back', NULL, NULL, '按了面板收起，清單上面寫做了什麼，10 秒內按旁邊的「復原」就回到原本的樣子。', NULL, NULL, 2, true),
	('section', 'confirm.chase', 'confirm', NULL, '追訂單的進度', NULL, NULL, NULL, 5, true),
	('steps', NULL, 'confirm.chase', NULL, NULL, NULL, ARRAY['案件是「訂單」時，按「查看」打開它', '按面板右上的「追進度」；「開發對話」多一則問進度的訊息，開發的人就看得到'], NULL, 1, true),
	('section', 'confirm.failed', 'confirm', NULL, '訊息說明', NULL, NULL, NULL, 6, true),
	('table', NULL, 'confirm.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '樣品還沒給客戶', '先按「給客戶」', '瀏覽器不給複製；網址已經選起來，請自己複製', '按 Ctrl+C'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'need', 'case', 'work-pm-case', '需求', '用平常講的話問，找出需求裡寫了什麼；客戶問問題時，拿原文回他。', NULL, NULL, 3, true),
	('section', 'need.put', 'need', NULL, '放需求', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'need.put', NULL, NULL, NULL, ARRAY['打開案件，按「需求」分頁', '按「放 PLAN」，選一個 .md 或 .txt 檔', '等需求整理好；整理時框裡寫「需求整理中 N／M 行，好了才能問」'], NULL, 1, true),
	('p', NULL, 'need.put', NULL, NULL, '再放一次就換成新的那一份。', NULL, NULL, 2, true),
	('section', 'need.ask', 'need', NULL, '問需求', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'need.ask', NULL, NULL, NULL, ARRAY['在最下面的框打客戶問題（例：什麼時候可以上線）', '按送出', '找到的那幾段需求原文接在下面'], NULL, 1, true),
	('section', 'need.found', 'need', NULL, '找到的結果', NULL, NULL, NULL, 3, true),
	('table', NULL, 'need.found', NULL, NULL, NULL, ARRAY['顯示文字', '意思', '相關的 N 段', '找到了，照原文回客戶', '不確定，最接近的 N 段', '沒有很像的，先列最接近的；看過再決定能不能用', '找不到相關的，換一個說法再問', '換幾個字再問，或在「開發對話」問開發的人', '需求還在準備，這一次沒找；等一下再問一次', '等一下，再問一次', '先放 PLAN，才能問', '這個案件還沒有需求，請開發的人按「放 PLAN」'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'quote', 'case', 'work-pm-case.quotation', '報價單', '客戶對項目滿意之後開報價單給他；客戶在同一個網址上看報價、填申請，送出就成為訂單，合約自己產生。', NULL, NULL, 4, true),
	('section', 'quote.open', 'quote', NULL, '開報價單', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'quote.open', NULL, NULL, NULL, ARRAY['在「案件」頁按那個案件的「查看」，案件的階段要是「客戶確認了」', '按面板下面一半的「報價」分頁，再按「開報價單」', '填每一項的「項目」「數量」「單價」；小計和合計自己算', '要多一項按「加一項」；拿掉一項按那一列右邊的垃圾桶；換順序拖曳那一列左邊的六個點', '看「有效期限」，先帶 30 天後的日期，可以改', '有「合約範本」那一格就選一份；只有一份範本時沒有這一格', '按「儲存」'], NULL, 1, true),
	('p', NULL, 'quote.open', NULL, NULL, '存好的報價單客戶還看不到。沒給客戶之前可以按「修改」，或按「刪除」再按「刪除」加編號的那一顆；刪掉就拿不回來。', NULL, NULL, 2, true),
	('section', 'quote.give', 'quote', NULL, '給客戶', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'quote.give', NULL, NULL, NULL, ARRAY['報價單存好之後，按案件面板右上角的「報價已給客戶」', '看過說明，再按一次「報價已給客戶」', '到「樣品」分頁複製「客戶網址」，傳給客戶'], NULL, 1, true),
	('p', NULL, 'quote.give', NULL, NULL, '案件的階段變成「已報價」。客戶用原本看樣品的那個網址，就看得到「報價單」。', NULL, NULL, 2, true),
	('section', 'quote.again', 'quote', NULL, '給客戶後的修改', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'quote.again', NULL, NULL, NULL, ARRAY['在「報價」分頁按「另開一張」，內容先帶原本那一張的', '改好按「儲存」，再按「報價已給客戶」'], NULL, 1, true),
	('p', NULL, 'quote.again', NULL, NULL, '另開一張之後，原本那一張馬上不能申請，客戶的網址上寫「報價單正在修改，好了會出現在這裡」；新的給了客戶，同一個網址就換成新的那一張。把還沒給的新的那一張刪掉，原本那一張恢復。', NULL, NULL, 2, true),
	('section', 'quote.order', 'quote', NULL, '客戶送出申請之後', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'quote.order', NULL, NULL, NULL, ARRAY['客戶在報價單下面填好申請，按「送出申請」，再按「確定送出」', '案件的階段變成「訂單」，選單的「案件」右邊多一則新訊息', '在「報價」分頁按「下載合約」，拿到 Word 檔'], NULL, 1, true),
	('p', NULL, 'quote.order', NULL, NULL, '客戶要填哪幾格，照那一份合約範本。合約產生之後，客戶資料、公司名稱、範本再改，這一份的內容不變。', NULL, NULL, 2, true),
	('section', 'quote.state', 'quote', NULL, '編號旁的狀態', NULL, NULL, NULL, 5, true),
	('table', NULL, 'quote.state', NULL, NULL, NULL, ARRAY['文字', '意思', '還沒給', '客戶還看不到，可以改、可以刪', '等客戶申請', '客戶看得到，還沒送出申請', '過期', '過了有效期限，客戶看得到、不能申請；按「另開一張」', '換成新的', '已經另開一張，客戶看不到這一張', '收回了', '案件退回「客戶確認了」，客戶看不到；再按「報價已給客戶」就看得到', '案件取消了', '客戶看不到', '已申請', '客戶送出申請，已經成為訂單'], 2, 1, true),
	('section', 'quote.failed', 'quote', NULL, '無法建立、儲存的原因', NULL, NULL, NULL, 6, true),
	('table', NULL, 'quote.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '還沒有合約範本，請管理員在「合約範本」放一份', '請管理員在「合約範本」頁新增一份', '第 1 項的名稱要 1–200 個字', '填那一項的名稱', '第 1 項的數量要是 1 到 1000000 的整數', '數量改成整數', '第 1 項的單價要是 0 到 1000000000 的整數', '單價改成整數，不收錢的填 0', '有效期限不能早於今天', '選今天或之後的日期', '這個案件已經有一張還沒給客戶的報價單', '改那一張，或先把它刪掉'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'design', 'work', 'work-pm-case', 'Design', '看樣品、在樣品上留言的地方；客戶用網址打開，公司的人從案件打開，看到的是同一份。', NULL, NULL, 3, true),
	('section', 'design.open', 'design', NULL, '打開', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'design.open', NULL, NULL, NULL, ARRAY['在「案件」按那個案件的「查看」，按「樣品」分頁', '按那一版的「打開」'], NULL, 1, true),
	('section', 'design.look', 'design', NULL, '看樣品', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'design.look', NULL, NULL, NULL, ARRAY['中間是樣品，可以直接按、直接填', '左邊「畫面」選要看哪一張；跟上一版不一樣的寫「有改」，新加的寫「新的」', '按最上面的「第 N 版」換一版看', '換寬度：按中間右上的「符合畫面」，選「電腦」或「手機」；選「Full」佔滿整個畫面，按「離開 Full」或 Esc 回來', '在樣品裡填過資料要重來，按「從頭開始」'], NULL, 1, true),
	('section', 'design.note', 'design', NULL, '留言', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'design.note', NULL, NULL, NULL, ARRAY['在右邊「留言」最下面的框寫修改意見，要附圖按「＋」', '要指出是哪裡：按「指出位置」，再點樣品上的那個地方，那裡出現號碼', '按送出'], NULL, 1, true),
	('p', NULL, 'design.note', NULL, NULL, '按一則留言，中間換到那一張，指著的地方亮起來。自己寫的可以「修改」「刪除」，刪除後 10 秒內按「復原」就放回來。', NULL, NULL, 2, true),
	('section', 'design.done', 'design', NULL, '標為已修改', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'design.done', NULL, NULL, NULL, ARRAY['改好、放上新的一版之後，在那一則留言按「標為已修改」', '那一則移到「已修改」；按錯了，在那裡按「標為待修改」放回來'], NULL, 1, true),
	('p', NULL, 'design.done', NULL, NULL, '客戶覺得還沒好，回覆那一則，它就自己回到「待修改」。', NULL, NULL, 2, true),
	('section', 'design.customer', 'design', NULL, '客戶可見內容', NULL, NULL, NULL, 5, true),
	('p', NULL, 'design.customer', NULL, NULL, '客戶打開業務給他的網址，不用登入，手機、電腦都能看。他看得到給過他的每一版樣品和每一則留言，看不到案件裡的「開發對話」。', NULL, NULL, 1, true),
	('table', NULL, 'design.customer', NULL, NULL, NULL, ARRAY['客戶按鈕', '執行結果', '「確認這一版」', '填名字、再按一次「確認這一版」，案件變成「客戶確認了」；報價之前他可以「取消確認」', '「報價單」', '業務給了報價單才看得到，他在這裡填申請、按「送出申請」'], 2, 2, true),
	('section', 'design.failed', 'design', NULL, '訊息說明', NULL, NULL, NULL, 6, true),
	('table', NULL, 'design.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '這個網址不能用了', '公司的人從案件的「樣品」重新按「打開」；客戶的要請業務給新的網址', '樣品裡還沒有這一頁', '樣品按到還沒做的頁；從左邊「畫面」選別張', '連不上，等一下再試', '等網路恢復再送，打的字還在'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'contract', 'work', 'work-pm-contract', '合約範本', '放自己公司的合約；客戶送出申請時，系統照範本換上客戶、項目、金額，產生那一張訂單的合約。', NULL, NULL, 4, true),
	('section', 'contract.write', 'contract', NULL, '準備 Word 檔', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'contract.write', NULL, NULL, NULL, ARRAY['用 Word 打開自己公司的合約', '在要換成訂單內容的地方打 {{欄位名稱}}，例如 {{客戶名稱}}、{{合計}}', '項目做成一個表格，在同一列的格子裡打 {{項次}}、{{項目}}、{{數量}}、{{單價}}、{{小計}}；產生合約時，有幾項就有幾列', '要客戶自己填的打 {{客戶填：名稱}}，例如 {{客戶填：統一編號}}；同一個名稱寫好幾次，客戶只填一次', '存成 .docx'], NULL, 1, true),
	('p', NULL, 'contract.write', NULL, NULL, '換上去的字，字型、大小、粗細照範本。一開始就有的「通用範例」可以下載來照著改；它不是法律意見。', NULL, NULL, 2, true),
	('section', 'contract.add', 'contract', NULL, '新增、換檔案', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'contract.add', NULL, NULL, NULL, ARRAY['在「合約範本」頁按「新增」，或某一列的「修改」', '填「名稱」，在「檔案」選 Word 檔', '看「檔案裡的欄位」列出來的對不對', '按「儲存」'], NULL, 1, true),
	('p', NULL, 'contract.add', NULL, NULL, '表單下面的「可用欄位」列出每一個可用欄位，按一下就複製寫法。換了檔案之後，新開的報價單用新的；已經給了客戶的報價單用原本那一份。', NULL, NULL, 2, true),
	('section', 'contract.delete', 'contract', NULL, '刪除', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'contract.delete', NULL, NULL, NULL, ARRAY['按那一份範本的「修改」，再按最下面那一列左邊的「刪除」', '面板收起，清單上面寫「已刪除」和名稱，旁邊是「復原」', '10 秒內按「復原」就放回來'], NULL, 1, true),
	('p', NULL, 'contract.delete', NULL, NULL, '刪掉之後開報價單選不到它；已經給了客戶的報價單照樣產生合約。一份範本都沒有時，不能開報價單。', NULL, NULL, 2, true),
	('section', 'contract.failed', 'contract', NULL, '檔案無法使用的原因', NULL, NULL, NULL, 4, true),
	('table', NULL, 'contract.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '要放 Word 檔（.docx）', '在 Word 裡另存成 .docx 再放', '檔案最大 5 MB', '把檔案裡的圖縮小', '這幾個欄位不認得：客戶地址', '改成「可用欄位」裡有的；要客戶填的改成 {{客戶填：客戶地址}}', '這幾個地方的 {{ 和 }} 沒有成對：{{數量', '補上 }}', '這幾個欄位要寫在表格裡：項目', '把每一項的欄位移到表格的同一列'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'watch', 'manage', 'manage-watch', '監控台', '打開一頁就看得到寄信、資安現在怎樣，哪裡要處理。', NULL, NULL, 1, true),
	('section', 'watch.open', 'watch', NULL, '打開監控台', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'watch.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「監控台」', '右邊「功能」選「寄信」或「資安」，左邊換成它的內容', '左邊「時間範圍」選「近 1 小時」「近 24 小時」「近 7 天」「近 30 天」'], NULL, 1, true),
	('p', NULL, 'watch.open', NULL, NULL, '畫面每 15 秒自己更新。', NULL, NULL, 2, true),
	('section', 'watch.board', 'watch', NULL, '看現況', NULL, NULL, NULL, 2, true),
	('p', NULL, 'watch.board', NULL, NULL, '左邊一件事一個框：現在的數字、跟前一段一樣長的時間比、長條圖。滑鼠移到一根長條上，寫出它的數字和時間。', NULL, NULL, 1, true),
	('table', NULL, 'watch.board', NULL, NULL, NULL, ARRAY['功能', '顯示項目', '寄信', '已寄出、寄送失敗、寄件服務切換、平均等待', '資安', '已封鎖請求、新增封鎖對象、登入失敗、寄出的安全信'], 2, 2, true),
	('p', NULL, 'watch.board', NULL, NULL, '功能停用或未連接時，左邊寫「<功能> 停用」或「<功能> 未連接」，按「到設定」去打開它；開始使用後這裡才有現況。', NULL, NULL, 3, true),
	('section', 'watch.event', 'watch', NULL, '處理注意事項', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'watch.event', NULL, NULL, NULL, ARRAY['右邊「注意事項」列出每一筆，嚴重的在上面；按一筆', '左邊寫事件說明、處理結果、最近的事件', '按「到…處理」，到能處理的那一頁', '按左上的「返回寄信」或「返回資安」回來'], NULL, 1, true),
	('p', NULL, 'watch.event', NULL, NULL, '「網域沒有接對」：請架站的人照那一筆寫的，補好接網域的程式；管理員下一次登入時再檢查，接對了就不列。', NULL, NULL, 2, true),
	('section', 'watch.alert', 'watch', NULL, '紅字說明', NULL, NULL, NULL, 4, true),
	('table', NULL, 'watch.alert', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '有信寄不出去', '到「信件」看被拒的原因，處理好再按「重寄」', '超過 1 分鐘', '信等太久才寄出，看「寄件服務切換」是不是也變多', '比前一段多兩成以上', '已封鎖請求變多，看「注意事項」裡是誰一直來', '是前一段的兩倍以上', '登入失敗變多，看是不是有人在試密碼'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'settings', 'manage', 'manage-watch.settings', '監控台的設定', '在站台上設定 Kunigo 連到哪些外部服務：寄信、Cloudflare；防火牆的規則、公司的資料、站台樣式、Kunigo 自己的更新也在這裡。儲存後馬上生效，不用改檔案、不用重新啟動站台。', NULL, NULL, 2, true),
	('section', 'settings.open', 'settings', NULL, '打開設定', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'settings.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「監控台」，再按上面的「設定」', '畫面是一格一格的卡片，一張一個服務：名稱、現在的狀態、一顆按鈕', '按卡片的按鈕'], NULL, 1, true),
	('table', NULL, 'settings.open', NULL, NULL, NULL, ARRAY['卡片', '按鈕', '執行結果', 'Resend、Cloudflare', '連接', '到對方的網站登入、按同意，回到這一頁就連上；連好之後按鈕變成「編輯」', 'SMTP', '設定', '打開寄信的設定，已經多好一個寄件服務等著填', '防火牆', '查看', '列出每一條規則：規則名稱、條件、Kunigo 的處理方式、Cloudflare 的狀態；雲端機房的清單也在這裡改', '公司', '設定、編輯', '打開公司名稱、公司網域、客服信箱、通知信的寄件人、站台網址、時區、閒置登出時間', '站台樣式', '編輯', '打開標題、標誌、主色、登入頁的背景、給搜尋引擎和 LINE 看的字和圖', '更新', '查看', '現在是哪一版、新版改了什麼；現在就更新，或讓它自己更新'], 3, 2, true),
	('section', 'settings.edit', 'settings', NULL, '修改設定', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'settings.edit', NULL, NULL, NULL, ARRAY['按那張卡片的「編輯」或「設定」，左邊換成它的設定，右邊是它的紀錄', '一列一項：左邊是名稱和說明，右邊是要填、要選的地方', '改了之後，最上面那一列寫「已修改：」和修改的項目', '按右上的「儲存」，儲存後就生效；按「取消」回到儲存好的樣子', '按「返回設定」回到卡片'], NULL, 1, true),
	('p', NULL, 'settings.edit', NULL, NULL, '密碼儲存後不再顯示，欄位寫「已設定，要更換才填」；留空就不更換。', NULL, NULL, 2, true),
	('p', NULL, 'settings.edit', NULL, NULL, '誰在什麼時候修改了什麼：看右邊的「紀錄」。密碼在紀錄裡只寫「已更換」。', NULL, NULL, 3, true),
	('section', 'settings.failed', 'settings', NULL, '無法儲存的原因', NULL, NULL, NULL, 3, true),
	('p', NULL, 'settings.failed', NULL, NULL, '最上面那一列用紅字寫原因，填的值都留著；修改好再按「儲存」。', NULL, NULL, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'mail', 'settings', 'manage-watch.settings', '寄信', 'Kunigo 寄出的每一封信，交給這裡設定的寄件服務寄；每一封信寄得怎樣在「信件」看。', NULL, NULL, 1, true),
	('section', 'mail.order', 'mail', NULL, '寄件順序', NULL, NULL, NULL, 1, true),
	('p', NULL, 'mail.order', NULL, NULL, '寄件服務一個一列，前面的數字是順序：依順序使用，前一個寄不出去換下一個；停用的跳過。', NULL, NULL, 1, true),
	('steps', NULL, 'mail.order', NULL, NULL, NULL, ARRAY['按那一列右邊的「修改」，它的設定展開在底下', '在「順序」那一列按「往上移」或「往下移」', '按右上的「儲存」'], NULL, 2, true),
	('section', 'mail.add', 'mail', NULL, '新增寄件服務', NULL, NULL, NULL, 2, true),
	('p', NULL, 'mail.add', NULL, NULL, '第一個 Resend：在「監控台」的「設定」按 Resend 那張卡片的「連接」，到 Resend 登入、按同意，回來就連上，清單多一個名稱是 Resend 的寄件服務。第一個 SMTP：按 SMTP 那張卡片的「設定」，照下面的表填，按右上的「儲存」。', NULL, NULL, 1, true),
	('p', NULL, 'mail.add', NULL, NULL, '再多加一個：', NULL, NULL, 2, true),
	('steps', NULL, 'mail.add', NULL, NULL, NULL, ARRAY['按任一張寄件服務卡片的「編輯」，再按「新增寄件服務」，清單多一列，它的設定展開在底下', '選「種類」：有 Resend 帳號選 Resend；用公司自己的郵件伺服器選 SMTP', '照下面的表填欄位', '按右上的「儲存」', '種類是 Resend 的，接著照「連接 Resend」做'], NULL, 3, true),
	('section', 'mail.fields', 'mail', NULL, '欄位', NULL, NULL, NULL, 3, true),
	('table', NULL, 'mail.fields', NULL, NULL, NULL, ARRAY['欄位', '種類', '填寫內容', '名稱', '都要', '清單上和紀錄裡顯示的名字', '連接', 'Resend', '不用填：儲存後按「連接 Resend」', '主機', 'SMTP', '郵件伺服器的設定說明裡寫的「SMTP 伺服器」，例：mail.example.com', '埠', 'SMTP', '587 STARTTLS 或 465 SSL；說明裡沒寫就選 587', '帳號', 'SMTP', '登入郵件伺服器的帳號，通常就是寄件的信箱；不用登入就留空', '密碼', 'SMTP', '登入郵件伺服器的密碼'], 3, 1, true),
	('note', NULL, 'mail.fields', NULL, NULL, '換了種類，密碼要重填，Resend 要重新連接。', NULL, NULL, 2, true),
	('section', 'mail.connect', 'mail', NULL, '連接 Resend', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'mail.connect', NULL, NULL, NULL, ARRAY['寄件服務儲存之後，按那一列的「修改」', '按「連接」那一列的「連接 Resend」，畫面換到 Resend', '在 Resend 登入，按同意', '回到這一頁，最上面寫「已連接 Resend」，那一列寫「已連接」'], NULL, 1, true),
	('p', NULL, 'mail.connect', NULL, NULL, '不用填 API 金鑰。Kunigo 只拿寄信的權限。', NULL, NULL, 2, true),
	('table', NULL, 'mail.connect', NULL, NULL, NULL, ARRAY['「連接」狀態文字', '意思', '處理方式', '儲存後才能連接', '這個寄件服務還沒儲存，或種類剛換成 Resend', '按右上的「儲存」，再按「連接 Resend」', '未連接', '還沒連接，輪到它時跳過', '按「連接 Resend」', '已連接', '用這個 Resend 帳號寄信', '不用做什麼', '要重新連接：<原因>', 'Resend 不再接受這次連接（例：在 Resend 那邊收回了），輪到它時跳過，信照樣排著', '按「重新連接」'], 3, 3, true),
	('table', NULL, 'mail.connect', NULL, NULL, NULL, ARRAY['頂列訊息', '處理方式', '先儲存或取消修改，再按一次', '按「儲存」或「取消」，再按「連接 Resend」', '沒有連接：在 Resend 沒有同意', '再按一次「連接 Resend」，在 Resend 按同意', '沒有連接：這一次連接已經過期，再按一次「連接」', '按了連接要在十分鐘內回來；再按一次', 'Resend 不接受連接：<原因>', '照 Resend 回的原因處理（例：站台的網址要是 https）', '連不上 Resend，等一下再試一次', '等一下再按一次', '這個寄件服務已經不在了，重新整理後再連接', '重新整理頁面'], 2, 4, true),
	('section', 'mail.off', 'mail', NULL, '停用、移除', NULL, NULL, NULL, 5, true),
	('p', NULL, 'mail.off', NULL, NULL, '按那一列的「修改」展開設定：關掉「啟用」，輪到它時跳過；按「移除」，清單上少掉這一列。兩個都要按右上的「儲存」才生效。', NULL, NULL, 1, true),
	('section', 'mail.failed', 'mail', NULL, '無法儲存的原因', NULL, NULL, NULL, 6, true),
	('table', NULL, 'mail.failed', NULL, NULL, NULL, ARRAY['頂列訊息', '處理方式', '每一個寄件服務都要有名稱', '每一列填名稱', '「<名稱>」要填主機', '那一列填主機', 'SMTP 的埠只能選 587 或 465', '選 587 或 465', '這一筆已經不存在，重新整理後再看', '重新整理頁面，再改一次'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'cloudflare', 'settings', 'manage-watch.settings', 'Cloudflare', '連接 Cloudflare 之後，黑名單和防火牆的規則也放到 Cloudflare 上，在請求到站台之前就擋掉；註冊用信箱、公司信箱轉寄也由這裡更新。', NULL, NULL, 2, true),
	('section', 'cloudflare.connect', 'cloudflare', NULL, '連接 Cloudflare', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'cloudflare.connect', NULL, NULL, NULL, ARRAY['在「監控台」的「設定」按 Cloudflare 那張卡片的「連接」，畫面換到 Cloudflare', '在 Cloudflare 登入，選一個要給 Kunigo 用的帳號，按同意', '接著的那一頁寫著要把這次連接交給哪一個站台網址：是自己的站台，按「交給這個站台」；不是就關掉那一頁', '回到「設定」，卡片寫「已連接」和帳號的名稱'], NULL, 1, true),
	('p', NULL, 'cloudflare.connect', NULL, NULL, '不用建權杖，也不用在 Cloudflare 上建清單、建規則，Kunigo 自己放上去。要換一個帳號：按卡片的「編輯」，再按「重新連接」。', NULL, NULL, 2, true),
	('section', 'cloudflare.fields', 'cloudflare', NULL, 'Cloudflare 套用項目', NULL, NULL, NULL, 2, true),
	('p', NULL, 'cloudflare.fields', NULL, NULL, '按卡片的「編輯」，下面列出放上去的每一樣，右邊寫放上去了沒。', NULL, NULL, 1, true),
	('table', NULL, 'cloudflare.fields', NULL, NULL, NULL, ARRAY['項目', '說明', '網域', '這個帳號底下的每一個網域，都套用擋黑名單和擋請求內容的規則', 'IP 清單', '名稱是 kunigo_block；黑名單上的 IP、網段整份寫入這一份清單', '每個網域的規則', '擋黑名單上的 IP、網段、國家、瀏覽器識別字、路徑，和網址帶著攻擊字串的請求', '登入頁的防護', 'Cloudflare 免費的受管規則和登入頁的速率限制，放在站台網址的那個網域'], 2, 2, true),
	('note', NULL, 'cloudflare.fields', NULL, NULL, 'Kunigo 更新版本時，規則跟著更新。', NULL, NULL, 3, true),
	('section', 'cloudflare.off', 'cloudflare', NULL, '停用', NULL, NULL, NULL, 3, true),
	('p', NULL, 'cloudflare.off', NULL, NULL, '按卡片的「編輯」，關掉「啟用」，按右上的「儲存」：黑名單和規則只由 Kunigo 擋，公司信箱轉寄不再更新。', NULL, NULL, 1, true),
	('section', 'cloudflare.failed', 'cloudflare', NULL, '連接、套用失敗', NULL, NULL, NULL, 4, true),
	('table', NULL, 'cloudflare.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '沒有連接：在 Cloudflare 沒有同意', '再按一次「連接」，在 Cloudflare 按同意', '沒有連接：只能選一個 Cloudflare 帳號，再按一次「連接」', '再按一次「連接」，在 Cloudflare 只選一個帳號', '沒有連接：這一次連接已經過期，再按一次「連接」', '按了連接要在十分鐘內回來；再按一次', '連不上 Cloudflare，等一下再試一次', '等一下再按一次', '先儲存或取消修改，再按一次', '按「儲存」或「取消」，再按「連接」', '要重新連接：<原因>', '按「連接」，在 Cloudflare 再同意一次', 'Cloudflare 上建不了 IP 清單：<原因>', '照 Cloudflare 回的原因處理，例：清單的數量滿了，到 Cloudflare 刪掉用不到的那一份；Kunigo 會自己再試', '站台網址不在這個 Cloudflare 帳號的網域底下', '到「公司」看「站台網址」對不對；對的話，用管那個網域的帳號重新連接'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'firewall', 'settings', 'manage-watch.settings', '防火牆', '看 Kunigo 照哪些規則擋人，Cloudflare 有沒有一起擋；哪些網路算雲端機房也在這裡改。', NULL, NULL, 3, true),
	('section', 'firewall.open', 'firewall', NULL, '打開防火牆', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'firewall.open', NULL, NULL, NULL, ARRAY['在「監控台」按最上面的「設定」', '按「防火牆」那張卡片的「查看」', '上面是「雲端機房」，下面是規則，一列一條：寫規則名稱、條件、Kunigo 的處理方式、Cloudflare 的狀態'], NULL, 1, true),
	('section', 'firewall.state', 'firewall', NULL, 'Cloudflare 那一欄', NULL, NULL, NULL, 2, true),
	('table', NULL, 'firewall.state', NULL, NULL, NULL, ARRAY['文字', '意思', '擋著', 'Cloudflare 那一層也在擋', '正在放上去', '剛改，等一下就好', '只有 Kunigo', 'Cloudflare 做不到這一種，Kunigo 照樣擋', '不用擋', '這一條只寄信，不擋人', '未連接、停用', '沒接 Cloudflare，或停用了；Kunigo 照樣擋', '要重新連接', '到「監控台」的「設定」，按 Cloudflare 那張卡片的「連接」'], 2, 1, true),
	('section', 'firewall.lift', 'firewall', NULL, '解除誤擋', NULL, NULL, NULL, 3, true),
	('section', 'firewall.cloud', 'firewall', NULL, '改雲端機房的清單', NULL, NULL, NULL, 4, true),
	('p', NULL, 'firewall.cloud', NULL, NULL, '從清單上的網路來、又一直登入失敗或送大量請求的，擋得比較快；從那裡正常登入、使用的不會被擋。', NULL, NULL, 1, true),
	('steps', NULL, 'firewall.cloud', NULL, NULL, NULL, ARRAY['按「雲端機房」那一列的「新增」，填網路編號（AS 後面的數字，例：16509），名稱會自己帶出來；不要的按「移除」', '按最上面的「儲存」'], NULL, 2, true),
	('steps', NULL, 'firewall.lift', NULL, NULL, NULL, ARRAY['到「黑名單」找他的 IP 或信箱', '按「修改」，再按面板最上面的「解除」'], NULL, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'company', 'settings', 'manage-watch.settings', '公司', '填公司的名稱、信箱、站台網址；每一封信和「支援」那一頁都照這裡寫。', NULL, NULL, 4, true),
	('section', 'company.edit', 'company', NULL, '修改公司資料', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'company.edit', NULL, NULL, NULL, ARRAY['在「監控台」按最上面的「設定」', '按「公司」那張卡片的「編輯」（第一次是「設定」）', '改好按右上的「儲存」'], NULL, 1, true),
	('section', 'company.fields', 'company', NULL, '欄位說明', NULL, NULL, NULL, 2, true),
	('table', NULL, 'company.fields', NULL, NULL, NULL, ARRAY['名稱', '填寫內容', '公司名稱', '信的主旨和頁尾寫的名字', '公司網域', '公司信箱 @ 後面那段（例：example.com）；改了之後新增的人員才用新的，原本的人員照舊', '客服信箱', '別人有問題時寫信來的地址', '通知信的寄件人', '寫成「名稱 <信箱>」；信箱的網域要在寄件服務驗證過', '站台網址', '打開站台的網址，信裡的連結也用它；儲存時檢查這個網址進不進得了站台', '時區', '畫面、信、紀錄上的時間照它寫', '閒置登出時間', '這麼久沒有人動滑鼠、打字，就要重新登入；5 到 1440'], 2, 1, true),
	('section', 'company.failed', 'company', NULL, '無法儲存的原因', NULL, NULL, NULL, 3, true),
	('p', NULL, 'company.failed', NULL, NULL, '最上面那一列寫原因，填的值都留著。', NULL, NULL, 1, true),
	('table', NULL, 'company.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '要填公司名稱', '填公司名稱', '公司網域的格式不對，例：example.com', '只填網域，不要 @ 和 https://', '客服信箱的格式不對，例：support@example.com', '填完整的信箱', '站台網址要是 https:// 或 http:// 開頭的完整網址', '前面補上 https://', '這個網址打不開 Kunigo', '請架站的人照 README 的「接上網域」把網域轉到 Kunigo，再儲存一次', '接網域的程式沒有帶訪客打的網域', '請架站的人在接網域的程式補上畫面寫的那一行，再儲存一次', '閒置登出要填 5 到 1440 分鐘', '填 5 到 1440 的數字'], 2, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'style', 'settings', 'manage-watch.settings', '站台樣式', '把站台換成自己公司的樣子：標題、標誌、顏色、背景，和搜尋引擎、LINE 上看到的字和圖。只管站台的畫面；信的樣子在「信件範本」。', NULL, NULL, 5, true),
	('section', 'style.edit', 'style', NULL, '修改站台樣式', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'style.edit', NULL, NULL, NULL, ARRAY['在「監控台」按最上面的「設定」', '按「站台樣式」那張卡片的「編輯」', '改一格，最上面的「預覽」馬上跟著變；這時站台還是原本的樣子', '按右上的「儲存」；每一個人下一次打開頁面就是新的樣子'], NULL, 1, true),
	('p', NULL, 'style.edit', NULL, NULL, '不想改了按「取消」。要換回 Kunigo 原本的，按那一格右邊的「改回預設」，再按「儲存」；那一格已經是原本的，這顆按鈕不能按。', NULL, NULL, 2, true),
	('section', 'style.fields', 'style', NULL, '欄位說明', NULL, NULL, NULL, 2, true),
	('table', NULL, 'style.fields', NULL, NULL, NULL, ARRAY['名稱', '填寫內容與用途', '標題', '1 到 50 個字；左上角、登入頁、瀏覽器分頁上的名字', '標誌', '按「選圖」放一張圖；左上角、登入頁、瀏覽器分頁、手機桌面的圖示都用它，各種大小自己做好', '客戶頁標誌', 'Design 和報價單上的標誌；沒放就用「標誌」那一個', '主色', '主要按鈕、連結、現在選的那一項；點顏色選，或打 # 加 6 碼', '登入頁的背景', '選「圖」放一張圖，或選「純色」挑一個顏色', '描述', '最多 200 個字；搜尋結果，和把站台網址貼到 LINE 時的那一段', '分享時的圖', '把站台網址貼到 LINE 時的圖，會裁成 1200 × 630；沒放就用標誌', '搜尋引擎收錄', '打開後 Google 這類搜尋引擎找得到登入頁；其他頁和給客戶的網址都找不到'], 2, 1, true),
	('section', 'style.logo', 'style', NULL, '標誌看不清楚時', NULL, NULL, NULL, 3, true),
	('p', NULL, 'style.logo', NULL, NULL, '標誌四周的空白會自己裁掉；在淺色或深色的底上看不清楚時，站台自己在它後面墊一塊底。預覽的「瀏覽器分頁」有淺色、深色各一個，放上去先看一眼。', NULL, NULL, 1, true),
	('section', 'style.failed', 'style', NULL, '無法儲存的原因', NULL, NULL, NULL, 4, true),
	('table', NULL, 'style.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '標題要 1–50 個字', '填標題，或改短', '描述最多 200 個字', '改短', '主色要寫成 # 加 6 碼，例：#2c5fa8', '照那個寫法填，或點顏色選', '背景的顏色要寫成 # 加 6 碼，例：#f2f2f1', '照那個寫法填，或點顏色選', '要放圖檔（PNG、JPG、WebP、SVG）', '換成這四種圖檔', '圖檔最大 10 MB', '換一張小一點的圖'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'update', 'settings', 'manage-watch.settings', '更新', 'Kunigo 現在是哪一版；有沒有新版到 GitHub 看，由架站的人自己換。人員、客戶、案件、信件、保險箱、各種設定都留著。', NULL, NULL, 6, true),
	('section', 'update.open', 'update', NULL, '查看目前版本', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'update.open', NULL, NULL, NULL, ARRAY['在「監控台」按最上面的「設定」', '「更新」那張卡片寫的編號，就是現在的版本'], NULL, 1, true),
	('section', 'update.new', 'update', NULL, '查看新版', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'update.new', NULL, NULL, NULL, ARRAY['按「更新」那張卡片的「查看」，在新分頁打開 GitHub 上的發布頁', '最上面那一版的編號比卡片上的大，就是有新版；底下寫改了什麼、換了之後要自己做什麼'], NULL, 1, true),
	('section', 'update.now', 'update', NULL, '更新版本', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'update.now', NULL, NULL, NULL, ARRAY['在發布頁下載新版的壓縮檔', '在放 Kunigo 的那台電腦，照壓縮檔裡 README 的「更新」一步一步做', '換好之後，正在用的人不用重新登入'], NULL, 1, true),
	('table', NULL, 'update.now', NULL, NULL, NULL, ARRAY['共用訊息', '處理方式', '資料庫還沒更新', '照那一頁寫的，先執行更新資料庫的那一行；執行完每一頁自己恢復', '程式比資料庫舊', '把 bin 換成那一頁寫的版本，再啟動'], 2, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'letters', 'manage', 'manage-mail-letters', '信件', '看 Kunigo 寄的每一封信寄得怎樣；寄不出去的，原因處理好之後按「重寄」。', NULL, NULL, 3, true),
	('section', 'letters.open', 'letters', NULL, '打開信件', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'letters.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「信件與信箱」，底下展開「信件」「註冊用信箱」，按「信件」', '上面是「查詢信件」，下面是「信件清單」：主旨、收件人、狀態、排入時間，一封一列，新的在上面', '要找某一封：在查詢區打主旨或收件人的字，或選狀態（例：只看被拒），清單馬上只列對得上的'], NULL, 1, true),
	('section', 'letters.state', 'letters', NULL, '狀態', NULL, NULL, NULL, 2, true),
	('table', NULL, 'letters.state', NULL, NULL, NULL, ARRAY['狀態', '意思', '排著', '等著寄；還沒設寄件服務、或全部停用時也是排著', '寄出中', '正在交給寄件服務', '已寄出', '寄件服務收下了', '被拒：<原因>', '每一個寄件服務都回了錯，確定沒寄出；後面是最後一個寄件服務回的原因', '不確定', '交給寄件服務之後沒有結果，不知道對方收到了沒'], 2, 1, true),
	('note', NULL, 'letters.state', NULL, NULL, '被拒、不確定是紅字。還有排著、寄出中的信時，清單每 15 秒自己更新。', NULL, NULL, 2, true),
	('section', 'letters.see', 'letters', NULL, '看一封信', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'letters.see', NULL, NULL, NULL, ARRAY['按那一列最右邊的「查看」，面板開在右邊，最上面寫「查看 主旨」', '面板寫主旨、收件人、狀態、排入時間、寄送過程', '「寄送過程」每寄一次一行：第幾次、時間、用哪一個寄件服務、結果；還沒寄過寫「還沒寄過」', '按「關閉」收起面板'], NULL, 1, true),
	('note', NULL, 'letters.see', NULL, NULL, '信的內文不顯示。', NULL, NULL, 2, true),
	('section', 'letters.retry', 'letters', NULL, '重寄', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'letters.retry', NULL, NULL, NULL, ARRAY['按那封信的「查看」，「寄送過程」寫每一次用哪一個寄件服務、被拒的原因', '原因在寄件服務（例：Resend 要重新連接、SMTP 的密碼不對）：到「監控台」的「設定」，按那個寄件服務的卡片，重新連接，或修好之後按「儲存」', '回到「信件」，按那封信的「查看」，再按面板右上的「重寄」（狀態是被拒、不確定才有）', '狀態回到「排著」，每一個寄件服務照順序重新試；面板最上面寫「已重寄」和主旨'], NULL, 1, true),
	('note', NULL, 'letters.retry', NULL, NULL, '不確定的信按「重寄」，面板最上面那一列會再確認一次：上一次可能其實寄到了，重寄可能讓對方收到兩封。', NULL, NULL, 2, true),
	('p', NULL, 'letters.retry', NULL, NULL, '誰在什麼時候重寄：面板最下面是那一封信的紀錄；「工具」裡的「紀錄…」是全部信件的紀錄。', NULL, NULL, 3, true),
	('table', NULL, 'letters.retry', NULL, NULL, NULL, ARRAY['面板訊息', '處理方式', '只有被拒、不確定的信可以重寄', '這封信已經排著或寄出了，不用再按', '找不到這封信，重新整理後再看', '重新整理這一頁'], 2, 4, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'testmail', 'manage', 'manage-testmail', '註冊用信箱', '在子網域上開一個只收信的信箱交給同事，拿去外面的網站註冊、收驗證信；收到的信轉到他的本人信箱，公司信箱的網域不受影響。', NULL, NULL, 4, true),
	('section', 'testmail.open', 'testmail', NULL, '打開註冊用信箱', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'testmail.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「信件與信箱」，底下展開「信件」「註冊用信箱」，按「註冊用信箱」', '上面是「查詢註冊用信箱」，下面是「註冊用信箱清單」：信箱、用途、使用人、狀態、建立時間，新的在上面', '要找某一個：在查詢區打信箱或用途的字，或選使用人、狀態，清單馬上只列對得上的'], NULL, 1, true),
	('section', 'testmail.subdomain', 'testmail', NULL, '第一次用的子網域，先加到 Cloudflare', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'testmail.subdomain', NULL, NULL, NULL, ARRAY['到 Cloudflare › Email Routing › 選網域 › Settings › Subdomains', '把子網域加進去（例：rd）', '回到 Kunigo 新增註冊用信箱'], NULL, 1, true),
	('note', NULL, 'testmail.subdomain', NULL, NULL, '一個子網域只要加一次，之後開在它上面的信箱不用再加。', NULL, NULL, 2, true),
	('section', 'testmail.add', 'testmail', NULL, '新增', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'testmail.add', NULL, NULL, NULL, ARRAY['按「查詢註冊用信箱」旁邊的「新增」，表單開在右邊', '填信箱名稱（@ 前面那一段）和子網域（例：rd），選網域', '「信箱」那一格寫出將建立哪一個信箱（例：rd01@rd.example.com）', '填用途（例：測金流商的註冊），選使用人', '按「儲存」；清單停在那一個信箱，狀態「建立中」，一分鐘左右自己變成「收信中」'], NULL, 1, true),
	('note', NULL, 'testmail.add', NULL, NULL, '註冊用信箱只收信，收到的信轉到使用人的本人信箱；不能拿來登入 Kunigo。信箱名稱、子網域、網域建立後不能改。', NULL, NULL, 2, true),
	('p', NULL, 'testmail.add', NULL, NULL, '要開好幾個差不多的：在表單上面的「對照」選一個現有的信箱，按「帶入」，子網域、網域、使用人照它填好。', NULL, NULL, 3, true),
	('section', 'testmail.edit', 'testmail', NULL, '換使用人、改用途', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'testmail.edit', NULL, NULL, NULL, ARRAY['按那一列最右邊的「修改」，表單開在右邊', '改用途，或換使用人，按「儲存」', '換了使用人：狀態回到「建立中」，一分鐘左右變成「收信中」，之後收到的信轉到新使用人的本人信箱'], NULL, 1, true),
	('p', NULL, 'testmail.edit', NULL, NULL, '一次換很多個信箱的使用人：勾那幾列，按清單上面的「一次改這 N 筆」，選使用人，按「改這 N 筆」。', NULL, NULL, 2, true),
	('p', NULL, 'testmail.edit', NULL, NULL, '誰在什麼時候新增、修改、刪除：修改的表單最下面是那一個信箱的紀錄；「工具」裡的「紀錄…」是全部信箱的紀錄。', NULL, NULL, 3, true),
	('section', 'testmail.state', 'testmail', NULL, '狀態', NULL, NULL, NULL, 5, true),
	('table', NULL, 'testmail.state', NULL, NULL, NULL, ARRAY['狀態', '意思', '建立中', '還沒交給 Cloudflare，或 Cloudflare 還沒回', '收信中', '轉寄規則建好了，寄到這個信箱的信會轉到本人信箱', 'Cloudflare 未接受：原因', 'Cloudflare 沒建成。照原因處理（例：子網域還沒加，就照上面的步驟加進去）；處理好之後 Kunigo 會自己再送，第一次隔 10 分鐘，之後越隔越久，最長一天。要馬上再送，把它刪掉再開一次'], 2, 1, true),
	('section', 'testmail.delete', 'testmail', NULL, '刪除', NULL, NULL, NULL, 6, true),
	('steps', NULL, 'testmail.delete', NULL, NULL, NULL, ARRAY['按那一列最右邊的「修改」，再按表單左下的「刪除」', '那一列馬上拿掉，清單上面寫「已刪除」和那個信箱，旁邊是「復原」', '10 秒內按「復原」就放回來；過了 10 秒，轉寄規則從 Cloudflare 刪掉'], NULL, 1, true),
	('p', NULL, 'testmail.delete', NULL, NULL, '使用人被停用或刪除時，他的註冊用信箱一起刪掉。刪掉的信箱不佔名稱，之後可以再開同一個。', NULL, NULL, 2, true),
	('section', 'testmail.failed', 'testmail', NULL, '無法新增的原因', NULL, NULL, NULL, 7, true),
	('p', NULL, 'testmail.failed', NULL, NULL, '表單最上面那一列寫原因，填的值都留著；改好再按「儲存」。', NULL, NULL, 1, true),
	('table', NULL, 'testmail.failed', NULL, NULL, NULL, ARRAY['表單訊息', '處理方式', '要填：信箱名稱、子網域、網域、用途、使用人', '把列出來的欄位填好；網域選單是空的時，先到「監控台」的「設定」按 Cloudflare 那張卡片的「連接」', '信箱名稱要 1–64 個小寫英文字母、數字、點、減號', '改成小寫英文字母、數字、點、減號，頭尾不是點', '子網域要 1–63 個小寫英文字母、數字、減號', '只填網域前面那一段（例：rd），頭尾不是減號', '用途要 1–100 個字', '把用途寫短', '這個信箱已經有人用了', '換一個信箱名稱或子網域'], 2, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'templates', 'manage', 'manage-mail-templates', '信件範本', '改 Kunigo 寄出的每一封信：字、圖、按鈕、顏色，直接在信上改。你能用的按鈕才會出現。', NULL, NULL, 5, true),
	('section', 'templates.open', 'templates', NULL, '打開信件範本', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'templates.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「信件與信箱」，再按「信件範本」', '左邊「每一種信」按一封；名稱下面寫它什麼時候寄', '中間是收信的人看到的樣子，姓名、時間這些是範例；最上面的「電腦」「手機」換寬度'], NULL, 1, true),
	('p', NULL, 'templates.open', NULL, NULL, '手機上一次看一塊，用最上面的「每一種信」「信」「設定」換。', NULL, NULL, 2, true),
	('section', 'templates.text', 'templates', NULL, '改字', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'templates.text', NULL, NULL, NULL, ARRAY['在信上點要改的字，直接打', '「主旨」和「預覽文字」在信的上面；預覽文字是收件匣裡主旨後面那一段', '要放收信人的姓名、公司名稱這類值，按「插入值」選一個；寄的時候換成那個人的', '按右上的「儲存」；下一封信就照新的寄，已經寄出去的不變'], NULL, 1, true),
	('table', NULL, 'templates.text', NULL, NULL, NULL, ARRAY['按鈕', '執行結果', '「粗體」「斜體」「連結」', '改選起來的那幾個字', 'Enter', '下面多一塊文字', 'Shift+Enter', '換行', 'Ctrl+Z、Ctrl+Y', '復原、重做'], 2, 2, true),
	('section', 'templates.block', 'templates', NULL, '區塊的新增、排序、刪除', NULL, NULL, NULL, 3, true),
	('p', NULL, 'templates.block', NULL, NULL, '信是一塊一塊排的：標題、文字、按鈕、資料表、圖片、分隔線。', NULL, NULL, 1, true),
	('steps', NULL, 'templates.block', NULL, NULL, NULL, ARRAY['按「新增區塊」選一種，加在現在這一塊的下面；也可以在空的一行打「/」', '換順序：按住那一塊左邊的把手拖，或按右邊的「上移」「下移」', '刪除：點那一塊，右邊「區塊設定」最下面按「刪除區塊」'], NULL, 2, true),
	('section', 'templates.this', 'templates', NULL, '區塊設定', NULL, NULL, NULL, 4, true),
	('p', NULL, 'templates.this', NULL, NULL, '在信上按一塊，右邊「區塊設定」就是它的設定。', NULL, NULL, 1, true),
	('table', NULL, 'templates.this', NULL, NULL, NULL, ARRAY['種類', '可調整項目', '文字', '「大小」「對齊」', '按鈕', '「按鈕文字」「連結目標」「對齊」', '資料表', '每一列的名稱和值；「新增列」、換順序、刪除', '圖片', '「換一張」「寬度」「對齊」「圖片說明」「連結目標」'], 2, 2, true),
	('section', 'templates.whole', 'templates', NULL, '標誌、顏色、頁尾', NULL, NULL, NULL, 5, true),
	('steps', NULL, 'templates.whole', NULL, NULL, NULL, ARRAY['在右邊按「整體設定」', '改標誌、顏色、文字的大小、按鈕的圓角、「站台稱呼」、頁尾', '按「儲存」'], NULL, 1, true),
	('p', NULL, 'templates.whole', NULL, NULL, '歡迎信以外的每一封都用這一份，改一次每一封都跟著變。歡迎信自己有一份：先在左邊按「歡迎信」，再按「整體設定」。', NULL, NULL, 2, true),
	('p', NULL, 'templates.whole', NULL, NULL, '公司名稱、客服信箱、站台網址在「監控台」設定的「公司」改。', NULL, NULL, 3, true),
	('section', 'templates.test', 'templates', NULL, '寄一封給自己', NULL, NULL, NULL, 6, true),
	('steps', NULL, 'templates.test', NULL, NULL, NULL, ARRAY['按最上面的「⋯」，按「寄一封給自己」', '最上面寫「正在寄到 <信箱>」；信寄到你的本人信箱，主旨前面有「測試：」'], NULL, 1, true),
	('p', NULL, 'templates.test', NULL, NULL, '還沒儲存的修改也會寄進去；寄得怎樣在「信件」看。', NULL, NULL, 2, true),
	('section', 'templates.back', 'templates', NULL, '還原版本', NULL, NULL, NULL, 7, true),
	('table', NULL, 'templates.back', NULL, NULL, NULL, ARRAY['還原項目', '操作方式', '上次儲存的樣子', '按「取消」', '之前儲存過的一版', '按「⋯」的「版本」，按那一個，再按「儲存」', 'Kunigo 原本的內容', '按「⋯」的「改回預設」，再按「儲存」', '原本的標誌、顏色、頁尾', '在「整體設定」按「改回預設」，再按「儲存」'], 2, 1, true),
	('section', 'templates.failed', 'templates', NULL, '訊息說明', NULL, NULL, NULL, 8, true),
	('p', NULL, 'templates.failed', NULL, NULL, '存不進去時，最上面那一列寫哪一封、缺什麼；改的都留著，哪一封都還沒存。', NULL, NULL, 1, true),
	('table', NULL, 'templates.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '少了到「設定密碼」的按鈕或連結，收信的人沒辦法設密碼', '按「新增區塊」選「按鈕」，「連結目標」選「設定密碼」', '少了到「不是我」的按鈕或連結，收信的人沒辦法登出別人的裝置', '按「新增區塊」選「按鈕」，「連結目標」選「不是我」', '按鈕要選連結目標', '點那顆按鈕，在右邊選「連結目標」', '按鈕要寫字', '點那顆按鈕，填「按鈕文字」', '資料表的每一列要有名稱', '填那一列的名稱，或刪掉那一列', '網址要是 http、https、mailto 開頭', '前面補上 https://', '文字的顏色在信紙上看不清楚', '換深一點或淺一點的顏色', '連結的顏色在信紙上看不清楚', '換深一點或淺一點的顏色', '文字的顏色在面板上看不清楚', '換深一點或淺一點的顏色', '要放圖檔（PNG、JPG、WebP、SVG、GIF）', '換成這幾種圖檔', '一張圖最大 1 MB', '換一張小一點的圖', '你還沒有本人信箱，請管理員在人員填上', '請管理員在「人員」填「本人信箱」'], 2, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'org', 'manage', 'manage-org', '組織與人員', '調整部門、角色、人員：部門底下有角色，人員拿到角色，就能用那個角色的功能。', NULL, NULL, 6, true),
	('section', 'org.open', 'org', NULL, '打開', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'org.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「組織與人員」，底下展開「人員」「角色」「部門」', '按其中一頁'], NULL, 1, true),
	('section', 'org.pages', 'org', NULL, '三頁的功能', NULL, NULL, NULL, 2, true),
	('table', NULL, 'org.pages', NULL, NULL, NULL, ARRAY['頁', '功能說明', '「人員」', '開帳號、換角色、發設定連結、更換密碼、停用、刪除', '「角色」', '決定那一種人能用哪些功能', '「部門」', '排部門的上下層，選負責人'], 2, 1, true),
	('p', NULL, 'org.pages', NULL, NULL, '查詢、新增、修改、一次改很多筆的操作，見「清單」那一篇。', NULL, NULL, 2, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'people', 'org', 'manage-org-people', '人員', '開帳號、換部門和角色、發設定連結、更換密碼、停用、刪除。', NULL, NULL, 1, true),
	('section', 'people.add', 'people', NULL, '新增人員', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'people.add', NULL, NULL, NULL, ARRAY['在「人員」頁按「新增」', '填「姓名」「英文全名」（例：Xiaoming.Wang）「本人信箱」', '選「部門」，再選「角色」，「角色」只列那個部門的；先選「角色」的話，「部門」自己帶出來', '還沒有要的角色：在「角色」打名稱直接新增，新增在選的那個部門底下', '要兼其他角色，在「兼任的角色」選，選一個加一個', '按「儲存」；「編號」和「公司信箱」新增好才有'], NULL, 1, true),
	('note', NULL, 'people.add', NULL, NULL, '新增好的人狀態是「建立」，不寄任何信、不能登入。', NULL, NULL, 2, true),
	('section', 'people.state', 'people', NULL, '狀態', NULL, NULL, NULL, 2, true),
	('table', NULL, 'people.state', NULL, NULL, NULL, ARRAY['狀態', '意思', '建立', '資料建好了，還不能登入', '辦好', '設定連結發了，歡迎信排進去寄；本人用連結設好密碼就能登入', '停用', '每一台裝置都登出，不能再登入'], 2, 1, true),
	('p', NULL, 'people.state', NULL, NULL, '刪除的人員不列在清單上。', NULL, NULL, 2, true),
	('section', 'people.ready', 'people', NULL, '辦好', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'people.ready', NULL, NULL, NULL, ARRAY['按那個人的「修改」', '按面板最上面那一列的「辦好」', '狀態變成「辦好」，最上面那一列寫出他的設定連結和到期時間，按「複製」交給他', '同一條連結也寫在歡迎信裡，寄到他的本人信箱'], NULL, 1, true),
	('section', 'people.code', 'people', NULL, '發設定連結', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'people.code', NULL, NULL, NULL, ARRAY['按那個人的「修改」，再按最上面那一列的「發設定連結」（狀態是「辦好」才有）', '最上面那一列寫出新的設定連結和到期時間，按「複製」交給他'], NULL, 1, true),
	('note', NULL, 'people.code', NULL, NULL, '他舊的、還沒用過的設定連結一起失效；同一條連結也寄一封信到他的本人信箱。他的舊密碼在用新連結設好之前照常能用。', NULL, NULL, 2, true),
	('section', 'people.password', 'people', NULL, '更換密碼', NULL, NULL, NULL, 5, true),
	('steps', NULL, 'people.password', NULL, NULL, NULL, ARRAY['按那個人的「修改」，再按最上面那一列的「更換密碼」（狀態是「辦好」才有）', '最上面那一列寫出會發生什麼，再按一次「更換密碼」', '最上面那一列寫出他的設定連結，按「複製」交給他；同一條連結也寄到他的本人信箱'], NULL, 1, true),
	('note', NULL, 'people.password', NULL, NULL, '舊密碼馬上不能用，他每一台裝置都登出；他用連結自己設新密碼，管理員看不到密碼。', NULL, NULL, 2, true),
	('section', 'people.mailbox', 'people', NULL, '改本人信箱', NULL, NULL, NULL, 6, true),
	('steps', NULL, 'people.mailbox', NULL, NULL, NULL, ARRAY['先跟本人確認是他要換', '按那個人的「修改」，改「本人信箱」，按「儲存」'], NULL, 1, true),
	('p', NULL, 'people.mailbox', NULL, NULL, '換好後寄一封信到原本的信箱，寫是你換的。7 天內他按信上的「不是我」就換回去，每一位管理員都會收到信。', NULL, NULL, 2, true),
	('p', NULL, 'people.mailbox', NULL, NULL, '換了 7 天內，發設定連結、更換密碼也會寄一封信到原本的信箱。還沒設過密碼的人，原本的信箱收不到這兩種信。', NULL, NULL, 3, true),
	('section', 'people.stop', 'people', NULL, '停用、刪除', NULL, NULL, NULL, 7, true),
	('steps', NULL, 'people.stop', NULL, NULL, NULL, ARRAY['按那個人的「修改」，再按最下面那一列左邊的「停用」或「刪除」', '最下面那一列換成確認，寫會發生什麼；打出他的姓名', '按「停用」或「刪除」'], NULL, 1, true),
	('p', NULL, 'people.stop', NULL, NULL, '停用和刪除都是：這個人每一台裝置馬上登出、不能再登入，寄一封通知信到他的本人信箱；不能恢復。停用、刪除的人不佔公司信箱。', NULL, NULL, 2, true),
	('section', 'people.failed', 'people', NULL, '無法儲存的原因', NULL, NULL, NULL, 8, true),
	('table', NULL, 'people.failed', NULL, NULL, NULL, ARRAY['面板訊息', '處理方式', '要填：姓名、英文全名、角色、本人信箱', '把列出來的欄位填好', '姓名要 1–100 個字', '把姓名寫短', '英文全名要用一個點分成名和姓，只用英文字母（例：Xiaoming.Wang）', '改成「名.姓」，只用英文字母', '本人信箱的格式不對', '填完整的信箱', '這個公司信箱已經有人用了', '英文全名和別人一樣，換一個寫法', '先選部門，才能新增角色', '先選「部門」，再打新角色的名稱'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'roles', 'org', 'manage-org-roles', '角色', '決定哪一種人能用哪些功能；人員拿到角色，就能用那個角色的功能。', NULL, NULL, 2, true),
	('section', 'roles.add', 'roles', NULL, '新增、修改角色', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'roles.add', NULL, NULL, NULL, ARRAY['在「角色」頁按「新增」，或某一列的「修改」', '填「名稱」，選「所屬部門」；「說明」寫這個角色做什麼', '在「可用功能」的「加功能」打名稱找，選一個就加進來', '按「儲存」'], NULL, 1, true),
	('section', 'roles.grant', 'roles', NULL, '可用功能', NULL, NULL, NULL, 2, true),
	('p', NULL, 'roles.grant', NULL, NULL, '只列這個角色有的，一個功能一列：名稱、在選單的哪裡、不能按哪些按鈕；都能按的寫「全部能用」。', NULL, NULL, 1, true),
	('steps', NULL, 'roles.grant', NULL, NULL, NULL, ARRAY['不給某一顆按鈕：點開那一列，取消那顆按鈕的勾', '拿掉一個功能：按那一列最右邊的叉叉', '選的是目錄時，裡面每一個畫面都給；只拿掉一個，點開目錄，按那個畫面的叉叉'], NULL, 2, true),
	('p', NULL, 'roles.grant', NULL, NULL, '一個人有好幾個角色時，有一個角色能按，他就能按。', NULL, NULL, 3, true),
	('section', 'roles.stop', 'roles', NULL, '停用', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'roles.stop', NULL, NULL, NULL, ARRAY['按那個角色的「修改」，再按最下面那一列左邊的「停用」', '最下面那一列換成確認；打出角色的名稱，按「停用」'], NULL, 1, true),
	('p', NULL, 'roles.stop', NULL, NULL, '停用之後它給的功能不再算；不能恢復。', NULL, NULL, 2, true),
	('section', 'roles.delete', 'roles', NULL, '刪除', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'roles.delete', NULL, NULL, NULL, ARRAY['按那個角色的「修改」，再按最下面那一列左邊的「刪除」', '面板收起，清單上面寫「已刪除」和名稱，旁邊是「復原」', '10 秒內按「復原」就放回來'], NULL, 1, true),
	('p', NULL, 'roles.delete', NULL, NULL, '還有人員是這個角色時不能刪除，最下面寫「還有 N 位人員是這個角色，先替他們換角色」。', NULL, NULL, 2, true),
	('section', 'roles.failed', 'roles', NULL, '無法儲存的原因', NULL, NULL, NULL, 5, true),
	('table', NULL, 'roles.failed', NULL, NULL, NULL, ARRAY['面板訊息', '處理方式', '要填：名稱、所屬部門', '把列出來的欄位填好', '名稱要 1–100 個字', '把名稱寫短', '說明最多 500 個字', '把說明寫短'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'depts', 'org', 'manage-org-depts', '部門', '排公司的部門和上下層，指定負責人。', NULL, NULL, 3, true),
	('section', 'depts.add', 'depts', NULL, '新增、修改部門', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'depts.add', NULL, NULL, NULL, ARRAY['在「部門」頁按「新增」，或某一列的「修改」', '填「名稱」', '選「上層部門」；最上層的部門選「沒有上層」。自己和自己底下的部門不在選項裡', '在「負責人」選人，可以選好幾位', '按「儲存」'], NULL, 1, true),
	('p', NULL, 'depts.add', NULL, NULL, '清單上的名稱照層級縮排，「上層部門」那一欄寫它的上層。', NULL, NULL, 2, true),
	('section', 'depts.stop', 'depts', NULL, '停用', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'depts.stop', NULL, NULL, NULL, ARRAY['按那個部門的「修改」，再按最下面那一列左邊的「停用」', '最下面那一列換成確認；打出部門的名稱，按「停用」'], NULL, 1, true),
	('p', NULL, 'depts.stop', NULL, NULL, '停用之後它給的功能不再算；不能恢復。', NULL, NULL, 2, true),
	('section', 'depts.delete', 'depts', NULL, '刪除', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'depts.delete', NULL, NULL, NULL, ARRAY['按那個部門的「修改」，再按最下面那一列左邊的「刪除」', '面板收起，清單上面寫「已刪除」和名稱，旁邊是「復原」', '10 秒內按「復原」就放回來'], NULL, 1, true),
	('p', NULL, 'depts.delete', NULL, NULL, '底下還有角色或子部門時不能刪除，最下面寫「這個部門底下還有 N 個角色或子部門，先搬走或刪除」。', NULL, NULL, 2, true),
	('section', 'depts.failed', 'depts', NULL, '無法儲存的原因', NULL, NULL, NULL, 4, true),
	('table', NULL, 'depts.failed', NULL, NULL, NULL, ARRAY['面板訊息', '處理方式', '要填：名稱', '填名稱', '名稱要 1–100 個字', '把名稱寫短', '找不到上層部門', '上層部門已經被刪除，重新選一個'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'catalog', 'manage', 'manage-catalog', '目錄管理', '排左邊的功能選單：有哪些目錄和畫面、叫什麼、照什麼順序、顯不顯示。', NULL, NULL, 7, true),
	('section', 'catalog.open', 'catalog', NULL, '打開目錄管理', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'catalog.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「目錄管理」', '左邊是目錄樹，點一項，右邊是它的設定'], NULL, 1, true),
	('note', NULL, 'catalog.open', NULL, NULL, '改了一格就存好，不用按儲存；下面寫「存好了」和名稱。每個人的選單，下一次打開頁就照新的。', NULL, NULL, 2, true),
	('section', 'catalog.edit', 'catalog', NULL, '改名稱、圖示、順序', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'catalog.edit', NULL, NULL, NULL, ARRAY['在「名稱」改字', '按「換圖示」，用英文的名稱或意思找（例：lock、money），點一個', '按「上移」「下移」換順序，或直接在目錄樹拖曳', '不想讓人看到，關掉「顯示」'], NULL, 1, true),
	('section', 'catalog.add', 'catalog', NULL, '加目錄、加畫面', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'catalog.add', NULL, NULL, NULL, ARRAY['加目錄：按目錄樹最下面的「＋ 新增目錄」，打名稱，按 Enter', '加畫面：按那個目錄右邊的「＋ 畫面」，打名稱，按 Enter', '畫面要填「網址」和「權限 ID」，再打開「顯示」'], NULL, 1, true),
	('p', NULL, 'catalog.add', NULL, NULL, '「網址」是程式裡已經有的畫面（例：WebMail/Index），請寫那個畫面的工程師給你。加好之後到「角色」選能用它的角色。', NULL, NULL, 2, true),
	('section', 'catalog.remove', 'catalog', NULL, '移除', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'catalog.remove', NULL, NULL, NULL, ARRAY['點那一項，按右上的「移除」', '看過會一起拿掉什麼，打出名稱', '按「移除這個畫面」或「移除這個目錄」'], NULL, 1, true),
	('note', NULL, 'catalog.remove', NULL, NULL, '移除就找不回來，只是不想顯示時，關掉「顯示」就好。', NULL, NULL, 2, true),
	('section', 'catalog.failed', 'catalog', NULL, '無法儲存的原因', NULL, NULL, NULL, 5, true),
	('table', NULL, 'catalog.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '填好網址和權限 ID 才能顯示', '先填「網址」和「權限 ID」，再打開「顯示」', '網址要寫成「控制器/動作」，例：Mail/Index', '照那個寫法填，前面不要加 /', '這個網址已經有別的畫面用了', '一個網址只能放一次', '這個權限 ID 已經有別的項目用了', '換一個權限 ID', '目錄管理和角色要一直進得來，它們和它們的上一層不能隱藏、移除、搬到別的目錄，網址也不能改', '這兩頁拿掉就沒有人改得回來，所以不能動'], 2, 1, true);

INSERT INTO help.help (type, code, parent_code, asset_code, title, body, items, column_count, sort_order, is_builtin) VALUES
	('article', 'ban', 'manage', 'manage-ban', '黑名單', '看誰被擋、為什麼被擋，手動擋人，或放行擋錯的人；手機也能用。', NULL, NULL, 8, true),
	('section', 'ban.open', 'ban', NULL, '打開黑名單', NULL, NULL, NULL, 1, true),
	('steps', NULL, 'ban.open', NULL, NULL, NULL, ARRAY['左邊選單「管理」裡按「黑名單」', '清單列出還擋著的每一筆：「值」「種類」「封鎖原因」「到期時間」「封鎖位置」「加入時間」'], NULL, 1, true),
	('p', NULL, 'ban.open', NULL, NULL, '到期、解除的不列出。新的一筆自己出現，不用重新整理。', NULL, NULL, 2, true),
	('section', 'ban.lift', 'ban', NULL, '解除', NULL, NULL, NULL, 2, true),
	('steps', NULL, 'ban.lift', NULL, NULL, NULL, ARRAY['按那一筆的「修改」，再按面板最上面的「解除」', '清單上面寫「已解除」，10 秒內按旁邊的「復原」就繼續擋'], NULL, 1, true),
	('p', NULL, 'ban.lift', NULL, NULL, '下一個請求就放行。他再犯，照規則再擋。', NULL, NULL, 2, true),
	('section', 'ban.add', 'ban', NULL, '手動擋', NULL, NULL, NULL, 3, true),
	('steps', NULL, 'ban.add', NULL, NULL, NULL, ARRAY['按「新增」，選「種類」', '填「值」，下面寫著例子', '選「到期時間」；不選就是「永久」', '按「儲存」'], NULL, 1, true),
	('table', NULL, 'ban.add', NULL, NULL, NULL, ARRAY['種類', '封鎖對象', 'IP、網段', '從那個地址、那一段地址來的', '國家', '從那個國家來的，填兩個英文字母（例：US）', '瀏覽器識別字', '識別字是這幾個字的程式', '路徑', '打開那個網址路徑的', '帳號', '那一位人員，填編號', '信箱、信箱網域', '用那個信箱、那個網域登入的，和從那個信箱、那個網域寄來的信'], 2, 2, true),
	('p', NULL, 'ban.add', NULL, NULL, '收到的信中了防火牆的規則，列的是「寄件人信箱」「寄件人網域」：他再寄來的信不收，登入不受影響。', NULL, NULL, 3, true),
	('section', 'ban.edit', 'ban', NULL, '改到期時間', NULL, NULL, NULL, 4, true),
	('steps', NULL, 'ban.edit', NULL, NULL, NULL, ARRAY['按那一筆的「修改」', '改「到期時間」，按「儲存」'], NULL, 1, true),
	('section', 'ban.failed', 'ban', NULL, '無法儲存的原因', NULL, NULL, NULL, 5, true),
	('table', NULL, 'ban.failed', NULL, NULL, NULL, ARRAY['顯示文字', '處理方式', '要填：種類、值', '把列出來的欄位填好', '「IP」的格式不對，例：203.0.113.7', '照例子的寫法改；其他種類也會寫例子', '203.0.113.7 已經在黑名單上', '不用再加；要改到期時間，按那一筆的「修改」', '這一筆會擋到你自己', '那是你現在用的 IP 或帳號，不能加', '沒有編號是 99050101 的人員', '到「人員」查他的編號', '到期時間要比現在晚', '選晚一點的時間'], 2, 1, true);
