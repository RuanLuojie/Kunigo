'use strict';

// StandardPage.js｜公版：列資料的頁共用的一份框架——查詢區、資料表、右邊面板裡的表單、欄位設定、紀錄。
//
// 每一頁只給一份定義（StandardPage.Start(page)），畫面和操作都由這裡做；資料都跟站台要，一次只拿畫面上那一頁。
//
// page：
//   root 畫查詢區和資料表的那一塊；panel 填資料的面板（Bootstrap 的 Offcanvas）；token 送出時帶的防偽權杖
//   kind 這一頁的代號，跟站台要資料時帶著；one 一筆叫什麼（例：人員）；empty 一筆都沒有時寫的字
//   name 一筆的名稱在資料的哪一欄；no 一筆的編號（查它的紀錄用）在資料的哪一欄；一筆的編號（id）是數字或一段字
//   add:false 資料是固定幾筆，沒有「新增」；edit:false 這一頁只看不改。一筆沒有可以改的欄位時，那一列的操作是「查看」，面板標題是「查看 <名稱>」；watch(row) 有還在等結果的列時回 true，資料表每 15 秒重新要一次這一頁；watch:true 是一直都要
//   groups 表單裡每一組名稱旁邊的說明（組名對到說明）；wire(ctx) 表單畫好之後叫一次，給這一頁接自己才有的事（例：用填的權杖跟站台要選項）
//     ctx：row、form、call(url, body)、read()、box(key)、fill(key, items) 換一個下拉選單的選項、hint(組名, 字, 樣子) 換一組名稱旁邊的說明、flag(字, 樣子) 寫在面板最下面、again(字) 跟站台要這一筆新的樣子、重畫面板；renew() 跟站台要清單和這一筆新的樣子，面板裡只顯示的那幾格就地換字，回這一筆（讀不到了是 undefined）
//   urls：options 下拉選單要列的東西（沒有要跟站台要的選項就不給）、list 一頁資料、log 一頁紀錄、save 儲存、act 對一筆做一件事
//   fields 欄位，每一個欄位是資料表的一欄、一個查詢項目、表單的一格，順序一樣：
//     key 顯示的字在資料的哪一欄（也是輸入框查詢、排序用的欄）；name 名稱
//     kind：沒寫是輸入框；pick 下拉選單；many 可以選好幾個；grants 能用的功能；count 是數字（unit 是後面的單位）
//       moment 日期和時間，none 是沒選時寫的字（例：一直擋）；switch 開關；secret 密碼、金鑰、權杖（不顯示存好的值，has 是「已經設定了」在資料的哪一欄，空著就是不更換）
//       rows 一筆裡面的好幾列（例：寄件服務）：of 是每一列的欄位（when(item) 是這一列才有；secret 的 resetBy 是哪幾欄換了它就要重填），label 是哪一欄當這一列的名稱，badge(item) 是名稱後面的小字，fresh() 給新的一列，add 是新增那顆按鈕的字
//     value 存的值在資料的哪一欄（pick、many、grants 用；沒寫就是 key）
//     items(options, form, row) 給選項；none 是下拉選單最前面多一項「沒有」的字；blank 是資料表裡沒有值時寫的字（沒寫是「—」）
//     list:false 不是資料表的欄、也不是查詢項目；form:false 不在表單裡；fixed 在表單裡只顯示、不能改（修改時才有）
//     live(form, row) 只顯示的欄位照表單現在填的值算出來的字（新增時也有）；copy 只顯示的值旁邊有「複製」；mono 等寬字；lines 值有好幾行：只顯示的照行排，能改的是好幾行的輸入框；warn(row) 這一筆的這一格要用警示色（例：信件的狀態是被拒）；mark(row) 這一格畫成標章：solid 深色、soft 淺色，空字串是不畫標章（例：客戶的種類）
//     once 建立後不能改：新增時才有這一格；when(row) 這一筆才有的欄位；group 表單裡排在哪一組；wide 自己佔一整列
//     tip 欄位下面的說明：一行字、好幾行字，或 tip(options, form, row) 照表單現在的值給
//     store:false 不存（只用來幫忙選別的欄位，例：先選部門再選角色）
//     pri 畫面窄到放不下時藏的先後（數字大的先藏，沒寫的不藏）；off 資料表先不顯示；need 必填；indent 縮排幾層在資料的哪一欄
//     first 新增時先填好的值（例：種類一開始是潛在客戶）
//     carry 很多筆可以一樣的欄位：對照時可以帶入，勾很多筆時可以一起改
//     create 可以打字新增一項，make(text, form) 跟站台新增、回 Promise（value 是新的那一項的值，why 是新增不了的原因）
//     word 查詢區的下拉列 items 給的每一項；沒寫 word 的輸入欄位，查詢區的下拉列資料裡含打的字的值；兩種都可以直接用打的字找，都是找「包含」
//     resets 改了它要清掉的欄位；sets(value, options) 選了它就知道的別的欄位的值
//   acts(row) 對這一筆的動作：key 動作的代號；name、icon；look 是按鈕的樣子，有寫的在面板最上面那一列，沒寫的是紅字、在最下面那一列；gone 是做了之後這一筆就不在清單上；stay 是做了之後面板不收起，照這一筆新的樣子重畫，最下面那一列寫做了什麼（例：重寄一封信）；keep 是做之前先把表單裡改的存起來，不用另外按儲存；
//     type：go 直接做；sure 再確認一次就做（warn 寫會發生什麼，不用打名稱）；ask 先確認（warn 寫會發生什麼，要打出名稱才能按）；undo 直接做、10 秒內可以復原；code 發一組只顯示一次的碼（可以選到期時間）
window.StandardPage = (function () {
    // 查詢區第一列放幾個查詢項目，其他的收在「更多條件」
    const ROW = 4;
    // 紀錄一頁幾筆：「紀錄…」的面板、修改面板裡這一筆的紀錄
    const LOG_PAGE = 20;
    const LOG_FEW = 5;
    // 匯出一次跟站台要幾筆；對照打字找時要幾筆
    const CHUNK = 500;
    const NEAR = 50;

    const icons = {
        plus: '<path d="M5 12h14"></path><path d="M12 5v14"></path>',
        pencil: '<path d="M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z"></path><path d="m15 5 4 4"></path>',
        trash: '<path d="M3 6h18"></path><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"></path><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"></path><line x1="10" x2="10" y1="11" y2="17"></line><line x1="14" x2="14" y1="11" y2="17"></line>',
        ban: '<circle cx="12" cy="12" r="10"></circle><path d="m4.9 4.9 14.2 14.2"></path>',
        download: '<path d="M12 15V3"></path><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"></path><path d="m7 10 5 5 5-5"></path>',
        save: '<path d="M15.2 3a2 2 0 0 1 1.4.6l3.8 3.8a2 2 0 0 1 .6 1.4V19a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"></path><path d="M17 21v-7a1 1 0 0 0-1-1H8a1 1 0 0 0-1 1v7"></path><path d="M7 3v4a1 1 0 0 0 1 1h7"></path>',
        columns: '<rect width="18" height="18" x="3" y="3" rx="2"></rect><path d="M9 3v18"></path><path d="M15 3v18"></path>',
        copy: '<rect width="14" height="14" x="8" y="8" rx="2" ry="2"></rect><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"></path>',
        history: '<path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"></path><path d="M3 3v5h5"></path><path d="M12 7v5l4 2"></path>',
        grip: '<circle cx="9" cy="12" r="1"></circle><circle cx="9" cy="5" r="1"></circle><circle cx="9" cy="19" r="1"></circle><circle cx="15" cy="12" r="1"></circle><circle cx="15" cy="5" r="1"></circle><circle cx="15" cy="19" r="1"></circle>',
        left: '<path d="m15 18-6-6 6-6"></path>',
        right: '<path d="m9 18 6-6-6-6"></path>',
            unfold: '<path d="m6 9 6 6 6-6"></path>',
        check: '<path d="M20 6 9 17l-5-5"></path>',
        lock: '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"></rect><path d="M7 11V7a5 5 0 0 1 10 0v4"></path>',
        eye: '<path d="M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0"></path><circle cx="12" cy="12" r="3"></circle>',
        send: '<path d="M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z"></path><path d="m21.854 2.147-10.94 10.939"></path>',
        unlock: '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"></rect><path d="M7 11V7a5 5 0 0 1 9.9-1"></path>',
        key: '<path d="m15.5 7.5 2.3 2.3a1 1 0 0 0 1.4 0l2.1-2.1a1 1 0 0 0 0-1.4L19 4"></path><path d="m21 2-9.6 9.6"></path><circle cx="7.5" cy="15.5" r="5.5"></circle>',
        x: '<path d="M18 6 6 18"></path><path d="m6 6 12 12"></path>',
        up: '<path d="m5 12 7-7 7 7"></path><path d="M12 19V5"></path>',
        down: '<path d="M12 5v14"></path><path d="m19 12-7 7-7-7"></path>',
        snow: '<path d="m10 20-1.25-2.5L6 18"></path><path d="M10 4 8.75 6.5 6 6"></path><path d="m14 20 1.25-2.5L18 18"></path><path d="m14 4 1.25 2.5L18 6"></path><path d="m17 21-3-6h-4"></path><path d="m17 3-3 6 1.5 3"></path><path d="M2 12h6.5L10 9"></path><path d="m20 10-1.5 2 1.5 2"></path><path d="M22 12h-6.5L14 15"></path><path d="m4 10 1.5 2L4 14"></path><path d="m7 21 3-6-1.5-3"></path><path d="m7 3 3 6h4"></path>'
    };
    const icon = (name) => '<svg class="sp-icon" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + icons[name] + '</svg>';
    // 主要動作的按鈕：圖示加文字
    const button = (look, pic, text, attrs) => '<button type="button" class="btn ' + look + ' d-inline-flex align-items-center gap-1 text-nowrap" ' + (attrs || '') + '>' + icon(pic) + '<span>' + text + '</span></button>';
    const esc = (text) => String(text).replace(/[&<>"]/g, (one) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[one]);
    const flip = (set, key) => { if (set.has(key)) set.delete(key); else set.add(key); };
    // 一個值是不是空的：沒填的字、一個都沒選
    const none = (value) => value === '' || value == null || (Array.isArray(value) && value.length === 0);
    // 可以有好幾個值的欄位
    const multi = (field) => ['many', 'grants'].includes(field.kind);
    // 最近一次按下去是不是用手指：用手指打開面板時焦點停在面板，不叫出鍵盤
    let touch = false;
    document.addEventListener('pointerdown', (event) => { touch = event.pointerType === 'touch'; }, true);

    function Start(page) {
        const root = page.root;
        const panel = page.panel;
        const main = document.getElementById('main');
        const urls = page.urls;
        const fields = page.fields;
        // 登入的人在這一頁沒有的按鈕：add 是新增，edit 是修改，其他是面板上的動作；沒有的不畫
        const denied = (main.dataset.denied || '').split(' ');
        const can = (key) => !denied.includes(key);
        // 存的值在哪一欄；查詢用哪一欄（下拉選單照存的值比，輸入框照顯示的字找）
        const vkey = (field) => field.value || field.key;
        const picked = (field) => field.kind === 'pick';
        const qkey = (field) => (picked(field) ? vkey(field) : field.key);
        const listed = fields.filter((one) => one.list !== false);
        // 有可以很多筆一起改的欄位，面板才有「對照」；也能修改的，資料表最前面才有勾選那一欄；欄位從第 LEAD 欄開始
        const MATCH = fields.some((one) => one.carry);
        const LEAD = MATCH && can('edit') ? 1 : 0;
        // 打開一筆的那一顆：平常是「修改」；只看不改的頁是「查看」
        // 打開一筆的那顆按鈕和面板標題：這一筆有可以改的欄位是「修改」，沒有是「查看」
        const Way = (row) => (page.edit !== false && can('edit') && fields.some((one) => one.form !== false && !one.fixed && !one.once && (!one.when || one.when(row))) ? { icon: 'pencil', name: '修改' } : { icon: 'eye', name: '查看' });
        // 下拉選單要列的東西：這一頁沒有要跟站台要的就是空的
        const offer = () => (urls.options ? call(urls.options) : Promise.resolve(null));
        const by = (key) => fields.find((one) => one.key === key);

        // 面板搬到內容區旁邊：貼著內容區的右邊，從內容區最上面到最下面；打開、收起時內容區的東西不動
        main.after(panel);
        main.parentElement.classList.add('sp-host');
        const edge = () => panel.style.setProperty('--sp-top', main.offsetTop + 'px');
        edge();
        const drawer = () => bootstrap.Offcanvas.getOrCreateInstance(panel);

        // 跟站台要資料、送出：連不上或站台沒照格式回是 null
        const call = (url, body) => fetch(url, body === undefined ? {} : {
            method: 'POST',
            headers: { RequestVerificationToken: page.token, 'Content-Type': 'application/json' },
            body: JSON.stringify(body)
        }).then((response) => (response.ok && !response.redirected ? response.json() : null)).catch(() => null);
        const lost = { kind: 'error', message: '連不上站台，等一下再試一次' };

        // 這一頁的設定：欄位的順序、顯示、凍結、欄寬、每頁幾筆記在這台瀏覽器，下次打開還在；查詢條件、勾選、沒存的內容只留到離開這一頁
        const saved = (() => { try { return JSON.parse(localStorage.getItem('sp:' + page.kind)) || {}; } catch (error) { return {}; } })();
        const keys = listed.map((one) => one.key);
        const view = {
            query: {}, more: false, len: [10, 25, 50, 100].includes(saved.len) ? saved.len : 10, sort: null, at: 0,
            order: [...(saved.order || []).filter((key) => keys.includes(key)), ...keys.filter((key) => !(saved.order || []).includes(key))],
            // hidden 是使用者取消勾選的欄，kept 是使用者自己勾出來的欄，auto 是畫面放不下時藏起來的欄；colW 是調過的欄寬
            hidden: new Set((saved.hidden || listed.filter((one) => one.off).map((one) => one.key)).filter((key) => keys.includes(key))), kept: new Set(saved.kept || []), auto: new Set(), colW: saved.colW || {},
            frozen: new Set(saved.frozen || []), head: saved.head !== false,
            // picked 是勾起來的那幾筆；drafts 是每一筆改過還沒存的內容；last 是剛存好的那一筆
            picked: new Map(), drafts: {}, last: 0
        };
        const Keep = () => localStorage.setItem('sp:' + page.kind, JSON.stringify({ len: view.len, order: view.order, hidden: [...view.hidden], kept: [...view.kept], colW: view.colW, frozen: [...view.frozen], head: view.head }));

        let options = {};     // 下拉選單要列的東西
        let data = { rows: [], total: 0, start: 0 };   // 畫面上這一頁的資料
        let table = null;     // 現在的 DataTable
        let fresh = false;    // 資料表剛畫：它第一次要資料就給手上這一頁，不再跟站台要
        let built = [];       // 資料表畫出來時用的排序
        let noteTimer = 0;
        let queryTimer = 0;
        let editing = null;   // 面板裡正在修改的那一筆；新增、改很多筆或面板收著時是 null
        let opener = null;    // 打開面板的那顆按鈕，面板收起後焦點回到它
        let openedId = null;  // 面板裡那一筆的編號：打開面板的那顆按鈕不在了（資料表重畫過），焦點回到這一筆的那一顆
        let sheet = null;     // 面板裡的表單：form 是表單，key 是哪一筆（新增是 new，改很多筆是空的），start 是剛打開時的值
        let turns = 0;        // 面板換過幾次內容：點外面的時候，那一下有沒有打開別的一筆
        let width = 0;
        let watchTimer = 0;   // 15 秒後重新要這一頁

        // 一個欄位在一筆資料上存的值、顯示的字
        const raw = (field, row) => {
            const value = row[vkey(field)];
            return multi(field) ? [...(value || [])] : value ?? '';
        };
        const text = (field, row) => {
            const value = row[field.key];
            return value == null || value === '' ? '' : field.kind === 'count' ? value + ' ' + field.unit : String(value);
        };
        const choices = (field, form, row) => (field.items ? field.items(options, form || {}, row || null) : []);
        // 標章：深色、淺色兩種
        const Mark = (look, words) => '<span class="badge ' + ({ solid: 'text-bg-dark', soft: 'bg-body-tertiary text-body border' }[look]) + '">' + words + '</span>';
        // 格子裡顯示的字：沒有值寫「—」；超過 16 個字的分成前段和最後 6 個字，放不下時省略前段的尾巴、最後 6 個字留著
        const Cell = (field, row) => {
            const chars = [...(text(field, row) || field.blank || '—')];
            const words = esc(chars.join(''));
            const inner = chars.length > 16 ? '<span class="sp-cut" title="' + words + '"><span class="sp-cut-a">' + esc(chars.slice(0, -6).join('')) + '</span><span class="sp-cut-b">' + esc(chars.slice(-6).join('')) + '</span></span>' : words;
            const toned = field.warn && field.warn(row) ? '<span class="sp-warn">' + inner + '</span>' : field.mark && field.mark(row) ? Mark(field.mark(row), inner) : inner;
            return field.indent ? '<span style="padding-left:' + (row[field.indent] || 0) * 1.25 + 'em">' + toned + '</span>' : toned;
        };
        // 名稱那一格的寬：這一塊裡最長的名稱；star 是名稱後面會有「*」
        const span = (list, star) => 'calc(' + Math.max(2, ...list.map((one) => Math.ceil([...one.name].reduce((sum, char) => sum + (char.charCodeAt(0) > 255 ? 1 : 0.56), 0) * 10) / 10)) + 'em + ' + (star ? '.75rem' : '0px') + ')';

        // 紀錄的一行：時間、誰、做了什麼；named 是要不要寫出是哪一筆
        const LogLine = (one, named) => '<li class="d-flex flex-wrap column-gap-3 py-1 sp-cap sp-log"><span class="text-nowrap">' + esc(one.at) + '</span><span class="text-nowrap sp-log-who">' + esc(one.who) + '</span>' +
            '<span>' + esc(one.act + (named ? ' ' + one.name : '') + (one.notes.length > 0 ? '：' + one.notes.join('；') : '')) + '</span></li>';
        const LogLines = (lines, named) => lines.map((one) => LogLine(one, named)).join('') || '<li class="sp-cap">沒有紀錄</li>';

        // 可以選好幾個的欄位：一顆下拉選單，選一個加一個；選好的一個一個排在上面，每一個後面有叉叉
        const Many = (field, id, values, items, hold) => {
            const box = document.createElement('div');
            box.className = 'sp-many';
            box.innerHTML = '<ul class="sp-many-list"></ul>';
            const adder = document.createElement('combo-field');
            adder.setAttribute('label', field.name);
            adder.setAttribute('fid', id);
            adder.setAttribute('empty', hold);
            box.append(adder);
            let all = items;
            let held = [];
            const label = (value) => (all.find((one) => one.value === value) || { label: value }).label;
            const draw = () => {
                box.firstElementChild.innerHTML = held.map((value) => '<li class="sp-many-one" data-value="' + esc(value) + '"><span>' + esc(label(value)) + '</span>' +
                    '<button type="button" aria-label="拿掉 ' + esc(label(value)) + '">' + icon('x') + '</button></li>').join('');
                adder.Fill(all.filter((one) => !held.includes(one.value)));
                adder.value = '';
            };
            Object.defineProperty(box, 'value', { get: () => [...held], set: (list) => { held = [...(list || [])]; draw(); } });
            box.Fill = (list) => { all = list; held = held.filter((value) => all.some((one) => one.value === value)); draw(); };
            const tell = () => box.dispatchEvent(new CustomEvent('change', { bubbles: true }));
            adder.addEventListener('change', (event) => { event.stopPropagation(); if (adder.value !== '') { held.push(adder.value); draw(); tell(); } });
            box.addEventListener('click', (event) => {
                const one = event.target.closest('.sp-many-one button');
                if (!one) return;
                held = held.filter((value) => value !== one.parentElement.dataset.value);
                draw();
                tell();
                adder.querySelector('button')?.focus();
            });
            box.value = values;
            return box;
        };

        // 能用的功能：只列這個角色有的，一個功能一列；上面一顆下拉選單，打名稱找來加。
        // 一列是名稱、在哪裡、不能按哪些按鈕；點開才看得到每一顆按鈕，勾著的能按；目錄那一列點開是裡面每一個畫面
        // 值是一串代碼：有的功能寫它的代碼，不能按的按鈕寫「-」加按鈕的代碼
        const Grants = (field, id, values, items, hold) => {
            const box = document.createElement('div');
            box.className = 'sp-many sp-grants';
            box.innerHTML = '<ul class="list-group"></ul>';
            const list = box.firstElementChild;
            const adder = document.createElement('combo-field');
            adder.setAttribute('label', '加功能');
            adder.setAttribute('fid', id);
            adder.setAttribute('empty', hold);
            adder.setAttribute('placeholder', '打名稱找，例如 客戶');
            box.prepend(adder);

            let held = [];
            const opened = new Set();
            const seatOf = (value) => items.findIndex((one) => one.value === value);
            // 一項的上面每一層，近的在前；一項裡面的每一個畫面
            const above = (one) => items.slice(0, seatOf(one.value)).reverse().reduce((out, up) => (up.level < (out[out.length - 1] || one).level ? [...out, up] : out), []);
            const inside = (one) => { const rest = items.slice(seatOf(one.value) + 1); const end = rest.findIndex((each) => each.level <= one.level); return end < 0 ? rest : rest.slice(0, end); };
            const pages = (one) => (one.page ? [one] : inside(one).filter((each) => each.page));
            const owner = (one) => [one, ...above(one)].find((each) => held.includes(each.value));
            const where = (one) => above(one).reverse().map((up) => up.label).join(' › ');
            const shut = () => box.dataset.off === 'true';
            const barred = (page) => page.parts.filter((part) => held.includes('-' + part.value));

            // 一列後面那一句：不能按的按鈕，都能按的寫全部能用
            const says = (one) => {
                const off = pages(one).filter((page) => barred(page).length > 0).map((page) => (one.page ? '' : page.label + '的') + barred(page).map((part) => part.label).join('、'));
                return (one.page ? '' : pages(one).length + ' 個畫面，') + (off.length > 0 ? '不能按：' + off.join('；') : '全部能用');
            };
            const drop = (one, from) => (shut() ? '' : '<button type="button" class="btn square-control-lg flex-shrink-0 text-body-tertiary" data-drop="' + esc(one.value) + '"' + (from ? ' data-from="' + esc(from.value) + '"' : '') + ' title="拿掉 ' + esc(one.label) + '" aria-label="拿掉 ' + esc(one.label) + '">' + icon('x') + '</button>');
            const buttons = (page) => page.parts.map((part) => '<label class="form-check d-inline-flex align-items-center gap-2 m-0 ps-0 sp-grant-part"><input type="checkbox" class="form-check-input m-0 float-none" data-part="' + esc(part.value) + '"' +
                (held.includes('-' + part.value) ? '' : ' checked') + (shut() ? ' disabled' : '') + '><span>' + esc(part.label) + '</span></label>').join('');
            const inner = (one) => '<div class="border-top ps-3 py-2"' + (opened.has(one.value) ? '' : ' hidden') + '><div class="sp-cap">能按的按鈕</div>' + (one.page ?
                '<div class="d-flex flex-wrap column-gap-3">' + buttons(one) + '</div>' :
                pages(one).map((page) => '<div class="d-flex align-items-start gap-2"><div class="row g-0 flex-fill align-items-start"><span class="col-12 col-md-3 sp-grant-part d-flex align-items-center">' + esc(page.label) + '</span><div class="col d-flex flex-wrap column-gap-3">' + buttons(page) + '</div></div>' + drop(page, one) + '</div>').join('')) + '</div>';
            const row = (one) => {
                const more = !one.page || one.parts.length > 0;
                const words = '<span>' + esc(one.label) + '</span><span class="sp-cap">' + esc(where(one)) + '</span><span class="sp-cap ms-md-auto text-md-end" data-says>' + esc(says(one)) + '</span>';
                return '<li class="list-group-item p-0" data-value="' + esc(one.value) + '"><div class="d-flex align-items-center">' +
                    (more ? '<button type="button" class="btn border-0 flex-fill d-flex flex-wrap align-items-center column-gap-2 text-start text-wrap h-auto" aria-expanded="' + opened.has(one.value) + '" data-open>' + icon(opened.has(one.value) ? 'unfold' : 'right') + words + '</button>' :
                        '<div class="flex-fill d-flex flex-wrap align-items-center column-gap-2 px-3 sp-grant-part">' + words + '</div>') + drop(one) + '</div>' + (more ? inner(one) : '') + '</li>';
            };
            const draw = () => {
                const mine = items.filter((one) => held.includes(one.value));
                list.innerHTML = mine.map(row).join('') || '<li class="list-group-item sp-cap">' + esc(field.blank) + '</li>';
                adder.hidden = shut();
                adder.Fill(items.map((one) => ({ value: one.value, label: one.label, hint: [where(one), one.page ? '' : pages(one).length + ' 個畫面', owner(one) ? '已經有' : ''].filter(Boolean).join('，') })));
                adder.value = '';
            };
            const show = (value) => { const at = list.querySelector('[data-value="' + CSS.escape(value) + '"]'); at.scrollIntoView({ block: 'nearest' }); (at.querySelector('button') || at).focus({ preventScroll: true }); };
            // 上層有了，底下各自的不用再記；沒有那個畫面，它不能按的按鈕也不用記
            const tidy = () => {
                held = held.filter((value) => { const one = items[seatOf(value)]; return !one || !above(one).some((up) => held.includes(up.value)); });
                const gone = items.filter((one) => one.page && !owner(one)).flatMap((page) => page.parts.map((part) => '-' + part.value));
                held = held.filter((value) => !gone.includes(value));
            };
            const tell = () => box.dispatchEvent(new CustomEvent('change', { bubbles: true }));

            Object.defineProperty(box, 'value', { get: () => [...held].sort(), set: (codes) => { held = [...(codes || [])]; draw(); } });
            box.Lock = (off) => { box.dataset.off = String(off); draw(); };
            adder.addEventListener('change', (event) => {
                event.stopPropagation();
                const one = items[seatOf(adder.value)];
                if (!one) return;
                const had = owner(one);
                if (!had) held.push(one.value);
                tidy();
                opened.add((had || one).value);
                draw();
                show((had || one).value);
                if (!had) tell();
            });
            list.addEventListener('click', (event) => {
                const open = event.target.closest('[data-open]');
                const out = event.target.closest('[data-drop]');
                if (open) {
                    const value = open.closest('[data-value]').dataset.value;
                    if (!opened.delete(value)) opened.add(value);
                    draw();
                    show(value);
                }
                if (out) {
                    const one = items[seatOf(out.dataset.drop)];
                    const from = items[seatOf(out.dataset.from)];
                    held = held.filter((value) => value !== (from || one).value);
                    // 從目錄裡拿掉一個畫面：目錄換成裡面其他的每一項
                    if (from) {
                        const path = [one, ...above(one)].map((each) => each.value);
                        const rest = [from, ...inside(from).filter((each) => path.includes(each.value) && !each.page)].flatMap((up) => inside(up).filter((each) => each.level === up.level + 1 && !path.includes(each.value)));
                        held.push(...rest.filter((each) => pages(each).length > 0).map((each) => each.value));
                    }
                    tidy();
                    draw();
                    adder.querySelector('button').focus();
                    tell();
                }
            });
            list.addEventListener('change', (event) => {
                const code = '-' + event.target.dataset.part;
                held = event.target.checked ? held.filter((value) => value !== code) : [...held, code];
                const at = event.target.closest('[data-value]');
                at.querySelector('[data-says]').textContent = says(items[seatOf(at.dataset.value)]);
            });
            box.value = values;
            return box;
        };

        // 欄位下面的說明：一行小字（可以好幾行），前面空出名稱的寬；沒有說明就拿掉。一行可以是一張表（一列一項，每一項幾格）
        const Tip = (box, words) => {
            const lines = (Array.isArray(words) ? words : [words || '']).filter((one) => one !== '');
            box.querySelector(':scope > .sp-tip')?.remove();
            box.classList.toggle(box.classList.contains('sp-wide') ? 'flex-sm-wrap' : 'flex-wrap', lines.length > 0);
            if (lines.length > 0) box.insertAdjacentHTML('beforeend', '<div class="sp-tip"><div class="sp-cap">' + lines.map((one) => (Array.isArray(one) ? '<table><tbody>' + one.map((cells) => '<tr>' + cells.map((cell) => '<td>' + esc(cell) + '</td>').join('') + '</tr>').join('') + '</tbody></table>' : '<div>' + esc(one) + '</div>')).join('') + '</div></div>');
        };

        // 開關：值是開著或關著
        const Switch = (field, id, value) => {
            const box = document.createElement('span');
            box.className = 'form-check form-switch m-0 sp-switch';
            box.innerHTML = '<input class="form-check-input" type="checkbox" role="switch" id="' + id + '">';
            Object.defineProperty(box, 'value', { get: () => box.firstElementChild.checked, set: (on) => { box.firstElementChild.checked = on === true || on === 'true'; } });
            box.value = value;
            return box;
        };

        // 一筆裡面的好幾列（例：寄件服務）：一列一塊，照順序排；點名稱展開它的欄位；每一列右邊是往上移、往下移、移除；最下面是新增
        const Rows = (field, id, values) => {
            const box = document.createElement('div');
            box.className = 'sp-rows';
            box.id = id;
            box.setAttribute('role', 'group');
            box.setAttribute('aria-label', field.name);
            box.style.setProperty('--sp-name', span(field.of, false));
            box.innerHTML = '<ol class="list-unstyled m-0"></ol><p class="sp-cap m-0 sp-rows-none">' + esc(field.blank || '') + '</p>' +
                '<div>' + button('btn-outline-secondary', 'plus', field.add, 'data-row="add"') + '</div>';
            const list = box.firstElementChild;
            let held = [];
            const open = new Set();
            const title = (item) => item[field.label] || field.add;
            // 一列的欄位：這一列才有的欄位才畫；裡面的控制項不算表單自己的欄位
            const body = (item, at) => {
                const area = document.createElement('div');
                area.className = 'row row-cols-1 gy-2 sp-row-body';
                field.of.filter((one) => !one.when || one.when(item)).forEach((one) => {
                    const as = ['pick', 'switch', 'secret'].includes(one.kind) ? one.kind : '';
                    const inner = pair(one, one.key, id + '-' + at + '-' + one.key, one.kind === 'secret' ? '' : one.kind === 'switch' ? item[one.key] : String(item[one.key] ?? ''), one.items ? one.items(item) : [],
                        { as, hold: as === 'secret' && item[one.has] ? '已設定，要更換才填' : as === 'pick' ? '選一個' : one.hold || '', tip: typeof one.tip === 'function' ? one.tip(item) : one.tip });
                    inner.dataset.field = 'row:' + one.key;
                    const control = inner.querySelector('[data-key]');
                    delete control.dataset.key;
                    control.dataset.sub = one.key;
                    area.append(inner);
                });
                return area;
            };
            const draw = () => {
                list.replaceChildren(...held.map((item, at) => {
                    const one = document.createElement('li');
                    one.className = 'sp-row';
                    one.dataset.at = at;
                    // 窄螢幕一行放不下時，右邊的小字和按鈕換到下一行，不把面板撐寬
                    one.innerHTML = '<div class="d-flex flex-wrap align-items-center gap-2 sp-row-head"><span class="sp-row-no">' + (at + 1) + '</span>' +
                        '<button type="button" class="btn p-0 border-0 d-inline-flex align-items-center gap-1 text-truncate sp-row-open" data-row="open" aria-expanded="' + open.has(item) + '">' + icon('right') + '<span class="text-truncate">' + esc(title(item)) + '</span></button>' +
                        '<span class="sp-cap text-nowrap me-auto sp-row-badge">' + esc(field.badge ? field.badge(item) : '') + '</span>' +
                        [['up', 'up', '往上移'], ['down', 'down', '往下移'], ['drop', 'trash', '移除']].map((act) => '<button type="button" class="btn btn-sm btn-outline-secondary d-inline-flex sp-row-act" data-row="' + act[0] + '" title="' + act[2] + '" aria-label="' + esc(act[2] + ' ' + title(item)) + '">' + icon(act[1]) + '</button>').join('') + '</div>';
                    if (open.has(item)) one.append(body(item, at));
                    return one;
                }));
                box.querySelector('.sp-rows-none').hidden = held.length > 0;
                list.querySelectorAll('[data-row="up"]')[0]?.toggleAttribute('disabled', true);
                [...list.querySelectorAll('[data-row="down"]')].pop()?.toggleAttribute('disabled', true);
            };
            Object.defineProperty(box, 'value', {
                get: () => held.map((item) => ({ ...item })),
                set: (rows) => { held = (Array.isArray(rows) ? rows : []).map((item) => ({ ...item })); open.clear(); draw(); }
            });
            const tell = () => box.dispatchEvent(new CustomEvent('change', { bubbles: true }));
            // 改了一列裡的欄位：記進那一列；名稱、名稱後面的小字跟著變；選了下拉選單，那一列的欄位照新的值重畫（例：種類換了，欄位不一樣）
            const take = (event) => {
                const control = event.target.closest('[data-sub]');
                if (!control || event.target === box) return;
                const line = control.closest('.sp-row');
                const item = held[Number(line.dataset.at)];
                item[control.dataset.sub] = typeof control.value === 'boolean' ? control.value : String(control.value ?? '').trim();
                line.querySelector('.sp-row-open span').textContent = title(item);
                line.querySelector('.sp-row-badge').textContent = field.badge ? field.badge(item) : '';
                if (event.type === 'change' && control.matches('combo-field')) {
                    event.stopPropagation();
                    // 換了種類這類的值：存好的密碼、金鑰不再算數，要重填
                    field.of.filter((one) => one.kind === 'secret' && (one.resetBy || []).includes(control.dataset.sub)).forEach((one) => { item[one.has] = false; item[one.key] = ''; });
                    line.querySelector('.sp-row-body').replaceWith(body(item, Number(line.dataset.at)));
                    tell();
                }
            };
            box.addEventListener('input', take);
            box.addEventListener('change', take);
            box.addEventListener('click', (event) => {
                const hit = event.target.closest('[data-row]');
                if (!hit) return;
                const at = Number((hit.closest('.sp-row') || { dataset: { at: -1 } }).dataset.at);
                const item = held[at];
                const swap = (to) => { [held[at], held[to]] = [held[to], held[at]]; };
                ({
                    add: () => { const made = field.fresh(); held.push(made); open.add(made); },
                    open: () => flip(open, item),
                    up: () => swap(at - 1),
                    down: () => swap(at + 1),
                    drop: () => { held.splice(at, 1); open.delete(item); }
                })[hit.dataset.row]();
                draw();
                if (hit.dataset.row !== 'open') tell();
                // 焦點留在同一列的名稱上；新增的停在它的第一個欄位
                const seat = { add: held.length - 1, up: at - 1, down: at + 1, drop: Math.min(at, held.length - 1), open: at }[hit.dataset.row];
                const line = list.children[seat];
                ((hit.dataset.row === 'add' && line.querySelector('.sp-row-body input')) || (line && line.querySelector('.sp-row-open')) || box.querySelector('[data-row="add"]')).focus({ preventScroll: true });
            });
            box.value = values;
            return box;
        };

        // 一組「名稱：控制項」。as 是 pick 用站台共用的下拉選單（act、find 是打字那一列的字、打字格的提示字，search 是下拉本身就是輸入框），many 是可以選好幾個，grants 是能用的功能，switch 是開關，secret 是不顯示的密碼，rows 是好幾列，area 是好幾行的輸入框，fixed 是只顯示的字，其他是一行的輸入框
        // need 是必填，名稱後面有「*」；hold 是空著時寫的字；tip 是下面的說明
        const pair = (field, key, id, value, items, more) => {
            // 只顯示的字：名稱對著第一行（sp-text 讓那一行跟旁邊輸入框裡的字同高）；好幾行的輸入框：名稱一樣在左邊那一欄，對著框裡的第一行（sp-area）；佔滿整列的（sp-wide）窄螢幕名稱移到上面
            const wide = field.wide && ['area', 'fixed'].includes(more.as);
            const flow = wide ? ' flex-column flex-sm-row gap-1 gap-sm-2 align-items-stretch align-items-sm-start sp-wide' : ' gap-2';
            const tall = ['many', 'grants', 'rows', 'area'].includes(more.as) || more.as === 'fixed';
            const box = document.createElement('div');
            box.className = 'col d-flex sp-pair' + (wide ? flow : flow + (tall ? ' align-items-start' : ' align-items-center')) + (more.as === 'area' ? ' sp-area' : '') + (more.as === 'fixed' ? ' sp-text' : '');
            box.dataset.field = key;
            box.innerHTML = '<label class="sp-name text-nowrap' + (tall && !['fixed', 'area'].includes(more.as) ? ' pt-1' : '') + (wide ? ' text-start text-sm-end' : '') + '" for="' + id + '">' + esc(field.name) + (more.need ? '<span class="sp-need" aria-hidden="true">*</span>' : '') + '</label>';
            if (more.as === 'fixed') {
                box.insertAdjacentHTML('beforeend', '<span class="sp-fixed' + (field.mono && value ? ' font-monospace' : '') + (field.lines ? ' sp-lines' : '') + (more.warn ? ' sp-warn' : '') + '" id="' + id + '">' + (more.mark ? Mark(more.mark, esc(value)) : esc(value || '—')) + '</span>' +
                    (field.copy ? button('btn-sm btn-outline-secondary', 'copy', '複製', 'data-copy="' + id + '"') : ''));
                Tip(box, more.tip);
                return box;
            }
            const one = more.as === 'many' ? Many(field, id, value, items, more.hold) : more.as === 'grants' ? Grants(field, id, value, items, more.hold) : more.as === 'switch' ? Switch(field, id, value) :
                more.as === 'rows' ? Rows(field, id, value) : document.createElement(more.as === 'pick' ? 'combo-field' : more.as === 'moment' ? 'date-time-field' : more.as === 'area' ? 'textarea' : 'input');
            one.dataset.key = key;
            if (more.as === 'pick') {
                one.setAttribute('label', field.name);
                one.setAttribute('fid', id);
                one.setAttribute('empty', more.hold);
                one.toggleAttribute('create', Boolean(more.create));
                if (more.act) one.setAttribute('act', more.act);
                if (more.find) one.setAttribute('placeholder', more.find);
                one.toggleAttribute('search', Boolean(more.search));
                one.Fill(items);
                one.value = value;
            }
            if (more.as === 'area') {
                one.className = 'form-control';
                one.id = id;
                one.rows = 6;
                one.placeholder = more.hold || '';
                one.toggleAttribute('aria-required', Boolean(more.need));
                one.value = value;
            }
            if (!more.as || more.as === 'secret') {
                one.type = more.as === 'secret' ? 'password' : 'text';
                one.autocomplete = more.as === 'secret' ? 'new-password' : 'off';
                one.className = 'form-control' + (more.as === 'secret' || field.mono ? ' font-monospace' : '');
                one.id = id;
                one.placeholder = more.hold || '';
                one.toggleAttribute('aria-required', Boolean(more.need));
                one.value = value;
            }
            if (more.as === 'moment') {
                one.className = 'flex-grow-1';
                one.setAttribute('fid', id);
                one.setAttribute('empty', field.none || '');
                one.setAttribute('value', value);
            }
            box.append(one);
            Tip(box, more.tip);
            return box;
        };
        // 一塊區域裡每一個控制項現在的值：好幾個值的是一串，開關是開或關，其他是字
        const read = (area) => [...area.querySelectorAll('[data-key]')].reduce((all, one) => ({ ...all, [one.dataset.key]: Array.isArray(one.value) || typeof one.value === 'boolean' ? one.value : String(one.value || '').trim() }), {});

        // 現在的查詢條件：輸入框、打關鍵字的下拉是包含打的字（數字的欄位只留數字），下拉選單是一樣
        const terms = () => ({
            has: Object.fromEntries(listed.filter((one) => !picked(one) && !none(view.query[one.key])).map((one) => [one.key, one.kind === 'count' ? view.query[one.key].replace(/\D/g, '') || view.query[one.key] : view.query[one.key]])),
            is: Object.fromEntries(listed.filter((one) => picked(one) && !none(view.query[vkey(one)])).map((one) => [vkey(one), view.query[vkey(one)]]))
        });
        const asking = () => listed.some((one) => !none(view.query[qkey(one)]));

        // 跟站台要畫面上那一頁；seek 是剛存好的那一筆，有的話要它所在的那一頁。回傳那一筆對不對得上現在的查詢條件
        async function Fetch(seek) {
            const got = await call(urls.list, { kind: page.kind, start: view.at * view.len, length: view.len, sort: view.sort ? view.sort.key : null, desc: Boolean(view.sort && view.sort.desc), ...terms(), seek: seek ? String(seek) : null });
            clearTimeout(watchTimer);
            // 一直都要的那種，這一次連不上，15 秒後照樣再要；連上了，連不上的那一句拿掉
            if (page.watch === true) watchTimer = setTimeout(Beat, 15000);
            if (!got) { Note(lost.message, null, 'sp-warn'); return true; }
            if ((document.getElementById('note') || {}).textContent === lost.message) Note('');
            data = got;
            view.at = Math.floor(got.start / view.len);
            if (typeof page.watch === 'function' && got.rows.some(page.watch)) watchTimer = setTimeout(Beat, 15000);
            // 這一頁沒有資料、前面還有（例：最後一頁唯一的一筆刪掉了）：換到最後一頁
            if (got.rows.length === 0 && got.total > 0) { view.at = Math.ceil(got.total / view.len) - 1; return Fetch(); }
            return got.seen;
        }
        // 時間到了：這一頁沒有在看（換到別的分頁）就先不要，15 秒後再看一次
        function Beat() {
            if (document.hidden) watchTimer = setTimeout(Beat, 15000); else Again();
        }
        // 重新要畫面上這一頁、畫進資料表：頁數沒變就只換資料，面板裡填到一半的不動
        async function Again() {
            await Fetch();
            if (!table) return;
            if (table.page.info().start !== data.start) { Grid(); return; }
            fresh = true;
            table.draw(false);
        }
        // 要資料、畫資料表
        async function Load(seek) {
            const seen = await Fetch(seek);
            Grid();
            typedFind.forEach((one) => Near(one, data.rows));
            return seen;
        }
        // 查詢區打字找的欄位（沒有固定幾個值、沒給 word 的選項）
        const typedFind = listed.filter((one) => !picked(one) && !one.word);
        // 查詢區的下拉第一項是「全部」；固定幾個值的、有 word 的列給的選項
        const queryItems = (one) => [{ value: '', label: '全部' }, ...(picked(one) || one.word ? choices(one).filter((item) => item.value !== '') : [])];
        // 打字找的欄位：清單列這幾筆資料在這一欄的值，同一個值只列一次；選著的值留著
        function Near(one, rows) {
            const box = root.querySelector('#query [data-key="' + qkey(one) + '"]');
            if (!box) return;
            const now = box.value;
            box.Fill([{ value: '', label: '全部' }, ...[...new Set([...rows.map((row) => String(row[one.key] ?? '').trim()), now].filter((text) => text !== ''))].map((text) => ({ value: text, label: text }))]);
        }

        // 下拉選單要列的東西：打開頁面時要一次，每存一次再要一次（名稱、選項可能變了）；查詢區的下拉選單跟著重列，選著的留著
        async function Refresh() {
            options = (await offer()) || options;
            listed.filter((one) => picked(one) || one.word).forEach((one) => {
                const box = root.querySelector('#query [data-key="' + qkey(one) + '"]');
                box.Fill(queryItems(one));
                box.value = view.query[qkey(one)] || '';
            });
        }

        // 畫查詢區、資料表的外框
        function Show() {
            root.innerHTML =
                // 查詢區和結果各一塊框，上下排；各自是：名稱一列（按鈕排在名稱旁邊）、一條線、內容
                '<form id="query" class="card mb-3" autocomplete="off" aria-labelledby="queryName" style="--sp-name:' + span(listed, false) + '">' +
                    '<div class="card-header d-flex flex-wrap align-items-center gap-3 sp-head"><h1 id="queryName" class="fs-body fw-semibold m-0 text-nowrap">查詢' + page.one + '</h1>' + (page.add === false || !can('add') ? '' : button('btn-primary', 'plus', '新增', 'id="add"')) +
                        '<button type="button" id="moreBtn" class="btn btn-outline-secondary dropdown-toggle text-nowrap ms-auto" aria-controls="qMore"></button></div>' +
                    '<div class="card-body">' +
                    '<div id="qMain" class="row row-cols-1 row-cols-md-2 row-cols-xl-4 g-2"></div>' +
                    '<div id="qMore" class="row row-cols-1 row-cols-md-2 row-cols-xl-4 g-2 mt-0"></div>' +
                    // 查詢項目一改就查，沒有「查詢」按鈕；右下是「清除條件」
                    '<div class="d-flex justify-content-end mt-3">' +
                    '<button type="button" id="clear" class="btn btn-outline-secondary text-nowrap">清除條件</button></div>' +
                '</div></form>' +
                '<section id="gridBox" class="card" aria-labelledby="listName">' +
                    '<div class="card-header d-flex flex-wrap align-items-center gap-2 sp-head"><h2 id="listName" class="fs-body fw-semibold m-0 me-2">' + page.one + '清單</h2>' +
                        // 勾了幾筆才出現的「一次改這 N 筆」
                        '<span id="bulk"></span><span id="note" class="me-auto d-flex align-items-center gap-2" role="status"></span>' +
                        // 名稱那一列的右邊：第幾筆到第幾筆、共幾筆；每頁幾筆；「工具」選單
                        '<span id="tally" class="text-body-secondary text-nowrap"></span>' +
                        '<span class="d-flex align-items-center gap-2 text-nowrap sp-len"><span>每頁</span><span id="lenBox"></span><span>筆</span></span>' +
                        '<div class="dropdown"><button type="button" id="tools" class="btn btn-outline-secondary dropdown-toggle text-nowrap" data-bs-toggle="dropdown" data-bs-auto-close="outside" aria-expanded="false">工具</button>' +
                        '<div class="dropdown-menu dropdown-menu-end p-0">' +
                            '<div id="toolList" class="py-1"><button type="button" class="dropdown-item d-flex align-items-center gap-2" data-tool="cols">' + icon('columns') + '<span>欄位…</span></button>' +
                            '<button type="button" class="dropdown-item d-flex align-items-center gap-2" data-tool="export">' + icon('download') + '<span>匯出</span></button>' +
                            '<button type="button" class="dropdown-item d-flex align-items-center gap-2" data-tool="log">' + icon('history') + '<span>紀錄…</span></button></div>' +
                            '<div id="colPanel" class="sp-cols" hidden>' +
                            '<div class="flex-shrink-0 px-3 pt-2 d-flex align-items-center"><label class="me-auto" for="headFix">凍結標題列</label><div class="form-check form-switch m-0"><input id="headFix" class="form-check-input" type="checkbox" role="switch"></div></div>' +
                            '<div class="flex-shrink-0 border-bottom px-3 py-2 d-flex align-items-center gap-2"><span class="me-auto">全部欄寬</span><button type="button" class="btn btn-sm btn-outline-secondary" data-width="auto">自動調整</button><button type="button" class="btn btn-sm btn-outline-secondary" data-width="even">平均分配</button></div>' +
                            '<div class="d-flex px-3 py-2 sp-cap"><span class="me-auto">欄位</span><span>凍結</span></div><ul id="cols" class="list-unstyled m-0"></ul>' +
                        '</div></div></div>' +
                    '</div>' +
                    '<div class="card-body">' +
                    '<table id="grid" class="table table-hover align-middle"></table>' +
                '</div></section>';

            // 每頁幾筆：站台共用的下拉選單
            const len = document.createElement('combo-field');
            len.id = 'len';
            len.setAttribute('label', '每頁筆數');
            len.setAttribute('fid', 'lenPick');
            len.setAttribute('empty', '');
            len.Fill([10, 25, 50, 100].map((one) => ({ value: String(one), label: String(one) })));
            len.value = String(view.len);
            document.getElementById('lenBox').append(len);

            // 查詢項目就是資料表的欄位，照同一個順序：第一列的先顯示，其他的收在「更多條件」，都是下拉選單：打字格一直都在，第一項是「全部」
            // 固定幾個值的選一個；其他的多一列「找「打的字」」
            listed.forEach((one, at) => {
                const more = { hold: '全部', as: 'pick', search: true, find: '搜尋' + one.name, create: !picked(one), act: picked(one) ? '' : '找「{}」' };
                document.getElementById(at < ROW ? 'qMain' : 'qMore').append(pair(one, qkey(one), 'q-' + one.key, '', queryItems(one), more));
            });
            More();
            document.getElementById('moreBtn').hidden = listed.length <= ROW;
            // 「工具」選單貼著視窗排（不佔內容區的位置），打開時內容區不會被撐高、多出捲軸
            bootstrap.Dropdown.getOrCreateInstance(document.getElementById('tools'), { popperConfig: (base) => ({ ...base, strategy: 'fixed' }) });
            Cols();
        }

        // 「更多條件」：收著時寫收起來的條件填了幾個；沒有填任何條件時「清除條件」不能按
        function More() {
            const filled = listed.slice(ROW).filter((one) => !none(view.query[qkey(one)])).length;
            document.getElementById('qMore').hidden = !view.more;
            const btn = document.getElementById('moreBtn');
            btn.textContent = view.more ? '收起條件' : '更多條件' + (filled > 0 ? '（已填 ' + filled + ' 個）' : '');
            btn.setAttribute('aria-expanded', String(view.more));
            document.getElementById('clear').disabled = !asking();
        }

        // 照查詢區現在填的條件查，從第一頁開始；勾起來的取消，免得改到查詢之後看不到的那幾筆
        function Query() {
            clearTimeout(queryTimer);
            view.query = read(document.getElementById('query'));
            view.picked.clear();
            view.last = 0;
            view.at = 0;
            More();
            Load();
        }

        // 現在要顯示的欄位，照順序：凍結的排在最前面
        const off = (key) => view.hidden.has(key) || (view.auto.has(key) && !view.kept.has(key));
        const shown = () => {
            const keep = view.order.filter((key) => !off(key)).map(by);
            return [...keep.filter((one) => view.frozen.has(one.key)), ...keep.filter((one) => !view.frozen.has(one.key))];
        };

        // 畫資料表；畫面窄到欄位放不下時，照 pri 一欄一欄藏（數字大的先藏），藏到放得下；凍結的、使用者自己勾出來的不藏
        // 能藏的都藏了還放不下：欄和欄靠近一點，長的字縮到放得下，最短 8 個字寬
        function Grid() {
            view.auto = new Set();
            const box = document.getElementById('gridBox');
            box.classList.remove('sp-tight');
            box.style.removeProperty('--sp-cut');
            Build();
            const wrap = () => document.getElementById('grid').parentElement;
            const next = () => shown().filter((one) => one.pri > 0 && !view.frozen.has(one.key) && !view.kept.has(one.key)).sort((a, b) => b.pri - a.pri)[0];
            while (wrap().scrollWidth > wrap().clientWidth + 1 && next()) { view.auto.add(next().key); Build(); }
            box.classList.toggle('sp-tight', wrap().scrollWidth > wrap().clientWidth + 1 && view.kept.size === 0);
            const over = wrap().scrollWidth - wrap().clientWidth;
            const widest = Math.max(0, ...[...box.querySelectorAll('.sp-cut')].map((one) => one.offsetWidth));
            if (over > 1 && widest > 0 && view.kept.size === 0) box.style.setProperty('--sp-cut', 'max(8em, ' + (widest - over - 1) + 'px)');
            width = wrap().clientWidth;
            Cols();
        }

        // 畫一次資料表：資料是手上這一頁；之後換頁、按表頭排序，資料表自己再跟站台要那一頁
        function Build() {
            // 舊的資料表拆掉之前先不聽它的重畫：拆的時候它還會畫一次，那時欄位已經換了
            if (table) { table.off('draw'); table.destroy(); document.getElementById('grid').replaceChildren(); }
            const cols = shown();
            const frozen = cols.filter((one) => view.frozen.has(one.key)).length;
            const box = document.getElementById('gridBox');
            box.classList.toggle('sp-headfix', view.head);
            const seat = view.sort ? cols.findIndex((one) => one.key === view.sort.key) : -1;
            built = seat < 0 ? [] : [[seat + LEAD, view.sort.desc ? 'desc' : 'asc']];
            const blank = asking() ? '找不到符合的資料' : page.empty;
            const give = (request, done) => done({ draw: request.draw, recordsTotal: data.total, recordsFiltered: data.total, data: data.rows });
            fresh = true;
            table = new DataTable('#grid', {
                serverSide: true,
                ajax: (request, done) => {
                    if (fresh) { fresh = false; give(request, done); return; }
                    // 排序跟畫出來時一樣就是只換頁；不一樣是按了表頭
                    const order = request.order.map((one) => [one.column, one.dir]);
                    if (JSON.stringify(order) !== JSON.stringify(built)) {
                        built = order;
                        view.sort = order.length > 0 ? { key: cols[order[0][0] - LEAD].key, desc: order[0][1] === 'desc' } : null;
                    }
                    view.at = Math.floor(request.start / request.length);
                    Fetch().then(() => give(request, done));
                },
                autoWidth: false, searching: false,
                pageLength: view.len,
                displayStart: data.start,
                order: built,
                columns: [
                    // 勾選：一列一個勾，表頭的勾是這一頁全選（畫好之後才放進表頭）；固定在最左邊；沒有可以很多筆一起改的欄位就沒有這一欄
                    ...[{
                        title: '', data: null, orderable: false, className: 'sp-fz sp-pick', width: '2.75rem',
                        render: (cell, type, row) => '<label class="sp-tick"><input type="checkbox" class="form-check-input" data-pick aria-label="勾選 ' + esc(row[page.name]) + '"' + (view.picked.has(row.id) ? ' checked' : '') + '></label>'
                    }].slice(0, LEAD),
                    // 每一欄都當成字：資料表不自己猜成數字（猜成數字會靠右排）
                    ...cols.map((one, at) => ({
                        title: esc(one.name), data: null, type: 'string',
                        className: [at < frozen ? 'sp-fz' : '', at === frozen - 1 ? 'sp-fz-end' : ''].join(' ').trim(),
                        render: (cell, type, row) => (type === 'display' ? Cell(one, row) : text(one, row))
                    })),
                    { title: '操作', data: null, orderable: false, className: 'sp-act', width: '6rem', render: (none, type, row) => button('btn-sm btn-outline-secondary', Way(row).icon, Way(row).name, 'data-act="edit"') }
                ],
                // 換頁：上一頁、頁碼、下一頁；頁多時第 1 頁和最後一頁的頁碼一直在，不另外放「第一頁」「最後一頁」
                layout: { topStart: null, topEnd: null, bottomStart: null, bottomEnd: { paging: { type: 'simple_numbers' } } },
                language: { zeroRecords: blank, emptyTable: blank, paginate: { previous: icon('left'), next: icon('right') }, aria: { orderable: '：按了照這一欄排', orderableReverse: '：按了反過來排', orderableRemove: '：按了不照這一欄排', paginate: { previous: '上一頁', next: '下一頁', number: '第 ' } } },
                // 修改中的那一筆、剛存好的那一筆，重畫之後一樣有底色
                createdRow: (line, row) => { line.dataset.id = row.id; line.classList.toggle('sp-on', Boolean(editing) && editing.id === row.id); line.classList.toggle('sp-last', row.id === view.last); }
            });
            // 資料表包進自己的框，左右、上下捲都在這個框裡
            const wrap = document.createElement('div');
            wrap.className = 'sp-scroll';
            document.getElementById('grid').before(wrap);
            wrap.append(document.getElementById('grid'));
            // 表頭最前面那一格：這一頁全選的勾
            [table.column(0).header()].slice(0, LEAD).forEach((first) => {
                (first.querySelector('.dt-column-title') || first).innerHTML = '<label class="sp-tick"><input type="checkbox" class="form-check-input" id="pickAll" aria-label="這一頁全選"></label>';
                first.removeAttribute('aria-label');
            });
            // 表頭：拖欄名換順序；右邊那條線拖了調寬、點兩下自動調寬；凍結的欄，欄名前面有取消凍結的按鈕
            cols.forEach((one, at) => {
                const head = table.column(at + LEAD).header();
                head.dataset.key = one.key;
                head.draggable = true;
                const grip = document.createElement('span');
                grip.className = 'sp-size';
                grip.title = '拖曳調寬，點兩下自動調寬';
                grip.addEventListener('click', (event) => event.stopPropagation());
                head.append(grip);
                if (!view.frozen.has(one.key)) return;
                const thaw = document.createElement('button');
                thaw.type = 'button';
                thaw.className = 'btn btn-sm sp-ice sp-thaw';
                thaw.title = '取消凍結';
                thaw.setAttribute('aria-label', '取消凍結 ' + one.name);
                thaw.setAttribute('aria-pressed', 'true');
                thaw.innerHTML = icon('snow');
                thaw.addEventListener('click', (event) => { event.stopPropagation(); view.frozen.delete(one.key); Keep(); Grid(); });
                head.prepend(thaw);
            });
            table.on('draw', Stick);
            Stick();
        }

        // 凍結的欄位各自貼在左邊第幾 px；第一欄從框的左邊再往外 1px 開始（跟樣式裡操作欄貼右邊的位置一樣）
        function Stick() {
            const grid = document.getElementById('grid');
            const wrap = grid.parentElement;
            // 凍結標題列時，資料表最高到內容區的底，往下捲時標題列留在上面；內容區剩的高度放不下幾筆（不到 320）時不限高，資料表跟著整頁捲
            const room = main.clientHeight - (wrap.getBoundingClientRect().top - main.getBoundingClientRect().top + main.scrollTop) - 72;
            wrap.style.maxHeight = view.head && room >= 320 ? room + 'px' : '';
            Size();
            // 名稱那一列右邊：這一頁是第幾筆到第幾筆、共幾筆
            document.getElementById('tally').textContent = data.total === 0 ? '共 0 筆' : '第 ' + (data.start + 1) + ' 到 ' + (data.start + data.rows.length) + ' 筆，共 ' + data.total + ' 筆';
            let left = -1;
            grid.querySelectorAll('thead th.sp-fz').forEach((head, at) => {
                [head, ...table.column(at).nodes().toArray()].forEach((cell) => { cell.style.left = left + 'px'; });
                left += head.offsetWidth;
            });
            Ticks();
        }

        // 勾選：每一列的勾照勾起來的那幾筆；表頭的勾是這一頁全勾、沒勾、勾了一部分；勾了幾筆，清單名稱旁邊出現「一次改這 N 筆」
        function Ticks() {
            if (LEAD === 0) return;
            table.rows().every(function () {
                const tick = this.node()?.querySelector('[data-pick]');
                if (tick) tick.checked = view.picked.has(this.data().id);
            });
            const on = data.rows.filter((one) => view.picked.has(one.id)).length;
            const all = document.getElementById('pickAll');
            all.checked = data.rows.length > 0 && on === data.rows.length;
            all.indeterminate = on > 0 && on < data.rows.length;
            document.getElementById('bulk').innerHTML = view.picked.size > 0 ? button('btn-outline-secondary', 'pencil', '一次改這 ' + view.picked.size + ' 筆', 'id="bulkEdit"') : '';
        }

        // 一欄剛好放得下的寬：欄名（連排序的箭頭）和這一頁每一筆裡最長的字
        const ruler = document.createElement('canvas').getContext('2d');
        function Fit(field) {
            const grid = document.getElementById('grid');
            const head = grid.querySelector('thead th[data-key="' + field.key + '"]');
            const cell = grid.querySelector('tbody td:not(.sp-pick):not(.dt-empty)') || head;
            const look = (one) => getComputedStyle(one);
            const wide = (words, one) => { ruler.font = look(one).fontWeight + ' ' + look(one).fontSize + ' ' + look(one).fontFamily; return ruler.measureText(words).width; };
            const pad = (one) => parseFloat(look(one).paddingLeft) + parseFloat(look(one).paddingRight);
            const em = parseFloat(look(cell).fontSize);
            const body = Math.max(0, ...data.rows.map((row) => wide(text(field, row) || field.blank || '—', cell) + (field.indent ? (row[field.indent] || 0) * 1.25 * em : 0))) + pad(cell);
            const top = wide(field.name + ' ↓', head) + pad(head) + (view.frozen.has(field.key) ? 28 : 0);
            return Math.ceil(Math.max(body, top, 48)) + 2;
        }

        // 欄寬：沒調過就由資料表自己排；調過（拖欄線、點兩下、平均分配）之後每一欄照記下來的寬，資料表比框窄時剩下的寬給操作欄
        function Size() {
            const grid = document.getElementById('grid');
            const sized = Object.keys(view.colW).length > 0;
            const box = document.getElementById('gridBox');
            box.classList.toggle('sp-sized', sized);
            box.classList.toggle('sp-auto', !sized);
            grid.style.width = '';
            if (!sized) return;
            const cols = shown();
            cols.forEach((one) => { view.colW[one.key] = view.colW[one.key] || Fit(one); });
            const sum = cols.reduce((all, one) => all + view.colW[one.key], 0);
            // 資料表至少跟框一樣寬；勾選欄 44；操作欄不寫寬，拿剩下的寬，最少 96
            grid.style.width = 'max(100%, ' + (sum + 44 * LEAD + 96) + 'px)';
            // 欄寬寫在表頭和 colgroup 兩個地方：資料表有 colgroup 時以它為準
            const each = (at) => (at < LEAD ? '44px' : at - LEAD < cols.length ? view.colW[cols[at - LEAD].key] + 'px' : '');
            ['thead th', 'colgroup col'].forEach((pick) => grid.querySelectorAll(pick).forEach((one, at) => { one.style.width = each(at); }));
        }
        // 把每一欄現在的寬記下來：第一次調寬時，其他欄留在原本的寬
        function Pin() {
            document.querySelectorAll('#grid thead th[data-key]').forEach((head) => { view.colW[head.dataset.key] = view.colW[head.dataset.key] || head.offsetWidth; });
        }

        // 資料表上面那一行：寫剛才做了什麼；能復原的後面有「復原」，10 秒後收掉
        function Note(words, undo, look) {
            const note = document.getElementById('note');
            clearTimeout(noteTimer);
            note.innerHTML = '<span class="' + (look || 'sp-done') + '">' + esc(words) + '</span>' + (undo ? '<button type="button" class="btn btn-link p-0">復原</button>' : '');
            if (undo) {
                note.querySelector('button').addEventListener('click', undo);
                noteTimer = setTimeout(() => note.querySelector('button')?.remove(), 10000);
            }
        }

        // 存完：那一筆捲到看得到的地方
        function Land(id) {
            const line = document.querySelector('#grid tr[data-id="' + id + '"]');
            if (!line) return;
            const wrap = document.getElementById('grid').parentElement;
            // 先在資料表自己的框裡捲（標題列底下才算看得到），再看內容區要不要捲
            const head = document.querySelector('#grid thead').offsetHeight;
            const inWrap = [line.getBoundingClientRect(), wrap.getBoundingClientRect()];
            wrap.scrollTop += Math.min(inWrap[0].top - inWrap[1].top - head, 0) + Math.max(inWrap[0].bottom - inWrap[1].bottom, 0);
            const inMain = [line.getBoundingClientRect(), main.getBoundingClientRect()];
            main.scrollTop += Math.min(inMain[0].top - inMain[1].top - 8, 0) + Math.max(inMain[0].bottom - inMain[1].bottom + 8, 0);
        }

        // 寫好之後：選項重要一次、資料表換到那一筆所在的那一頁、那一筆有底色；資料表上面寫做了什麼
        // id 是 0 就留在原本那一頁（改很多筆、那一筆已經不在清單上）
        async function Done(id, words, undo) {
            view.last = id;
            await Refresh();
            const seen = await Load(id);
            Land(id);
            Note(words + (seen ? '' : '（不符合現在的查詢條件，清單上看不到）'), undo);
            Back(id);
        }

        // 跟站台要一筆現在的樣子；讀不到了（例：被別人刪掉）是 undefined
        async function Now(id) {
            const got = (await call(urls.list, { kind: page.kind, start: 0, length: view.len, sort: null, desc: false, seek: String(id) })) || { rows: [] };
            return got.rows.find((one) => String(one.id) === String(id));
        }

        // 做了之後面板不收起（例：重寄一封信）：資料表照現在的條件重新要，面板照這一筆新的樣子重畫，最上面那一列寫做了什麼
        // 這一筆讀不到了（例：同時被別人刪掉）：面板收起，做了什麼寫在資料表上面
        async function Stay(id, words) {
            await Again();
            const now = await Now(id);
            if (!now) { Shut(true); Note(words); return; }
            const from = opener;
            Open(now);
            opener = from;
            const said = panel.querySelector('.sp-flag');
            said.className = 'sp-flag me-auto';
            said.textContent = words;
            panel.querySelector('.sp-form-head [data-act="cancel"]').focus({ preventScroll: true });
        }

        // 離開面板裡現在的東西：修改中的那一列不再有底色
        // done 是存好了或刪掉了；不是的話，表單改過還沒存的內容留著，下次打開同一筆時還在
        function Leave(done) {
            if (sheet && sheet.key) {
                const typed = read(sheet.form);
                if (!done && JSON.stringify(typed) !== sheet.start) view.drafts[sheet.key] = typed; else delete view.drafts[sheet.key];
            }
            sheet = null;
            editing = null;
            document.querySelectorAll('#grid tr.sp-on').forEach((one) => one.classList.remove('sp-on'));
        }

        // 收起面板
        function Shut(done) {
            Leave(done);
            drawer().hide();
        }

        // 面板要收起時（按「取消」、按 Esc、存好了）：焦點原本在面板裡的，回到打開面板的那顆按鈕
        panel.addEventListener('hide.bs.offcanvas', (event) => {
            const inside = event.target.contains(document.activeElement);
            Leave();
            const same = document.querySelector('#grid tr[data-id="' + openedId + '"] [data-act="edit"]');
            if (inside) (opener && opener.isConnected ? opener : same || main).focus({ preventScroll: true });
        });

        // 點面板外面的任何地方：那一下照樣做它的事（按鈕、選單），做完面板收起；那一下打開的是別的一筆，面板就換成那一筆
        // 按下去在面板裡、放開在外面的（例：選取輸入框裡的字）不算；用鍵盤按外面的按鈕也不算
        let outside = false;
        const beyond = (event) => panel.classList.contains('show') && !event.composedPath().includes(panel);
        document.addEventListener('pointerdown', (event) => { outside = beyond(event); }, true);
        document.addEventListener('click', (event) => {
            if (!outside || event.detail === 0 || !beyond(event)) return;
            const seen = turns;
            setTimeout(() => {
                if (turns !== seen || !panel.classList.contains('show')) return;
                const kept = Boolean(sheet && sheet.key && JSON.stringify(read(sheet.form)) !== sheet.start);
                Shut();
                if (kept) Note('還沒儲存，再打開會在', null, 'sp-cap');
            });
        }, true);

        // 面板收起、資料表重畫之後，焦點回到那一筆的「修改」（那一筆不在這一頁就不動）
        const Back = (id) => document.querySelector('#grid tr[data-id="' + id + '"] [data-act="edit"]')?.focus({ preventScroll: true });

        // 把一樣東西放進面板、打開面板。面板蓋在內容區右邊，查詢區和資料表不動
        function Slide(inner, name, from) {
            opener = from;
            turns += 1;
            edge();
            panel.replaceChildren(inner);
            panel.setAttribute('aria-label', name);
            drawer().show();
            return panel;
        }

        // 打開填資料的面板：row 是要修改的那一筆，新增時是 null；many 是勾起來要一起改的那幾筆
        function Open(row, many) {
            const from = document.activeElement;
            Leave();
            editing = row;
            openedId = row && !many ? row.id : null;
            const form = Form(row, many);
            Slide(form, many ? '一次改 ' + many.length + ' 筆' : row ? Way(row).name + ' ' + row[page.name] : '新增' + page.one, from);
            sheet = { form, key: many ? '' : row ? String(row.id) : 'new', start: JSON.stringify(read(form)) };
            // 上次改過還沒存的內容放回表單
            if (view.drafts[sheet.key]) form.Draft(view.drafts[sheet.key], JSON.parse(sheet.start));
            document.querySelectorAll('#grid tbody tr').forEach((one) => one.classList.toggle('sp-on', row !== null && one.dataset.id === String(row.id)));
            // 焦點移進面板：停在第一個欄位；用手指打開的停在面板，不叫出鍵盤
            (touch ? panel : panel.querySelector('.sp-fields input, .sp-fields textarea, .sp-fields button') || panel).focus({ preventScroll: true });
        }

        // 打開這一頁的紀錄：新的在上面，刪掉的那幾筆也在；一次只拿一頁（20 筆），最上面那一列右邊是「關閉」，底下照操作的人、哪一筆查，最下面是第幾筆到第幾筆、共幾筆和換頁
        function OpenLog() {
            Leave();
            const box = document.createElement('div');
            box.className = 'd-flex flex-column h-100 sp-form';
            box.innerHTML =
                '<div class="offcanvas-header flex-shrink-0 py-2 border-bottom gap-2 sp-form-head"><h2 class="fs-body fw-semibold m-0 me-auto">' + page.one + '的紀錄</h2><button type="button" class="btn btn-outline-secondary" data-act="close">關閉</button></div>' +
                '<div class="flex-shrink-0 border-bottom px-3 py-2 sp-form-bar"><div class="row row-cols-1 row-cols-lg-2 gx-3 gy-2 sp-log-query" style="--sp-name:4em"></div></div>' +
                '<div class="offcanvas-body sp-groups"><div class="sp-group"><ul class="list-unstyled m-0"></ul></div></div>' +
                '<div class="flex-shrink-0 border-top px-3 py-2 d-flex flex-wrap align-items-center gap-2 sp-form-foot">' +
                    '<span class="text-body-secondary text-nowrap me-auto sp-log-tally" role="status"></span>' +
                    '<nav aria-label="紀錄換頁"><ul class="pagination m-0">' +
                        '<li class="page-item"><button type="button" class="page-link" data-go="-1" aria-label="上一頁">' + icon('left') + '</button></li>' +
                        '<li class="page-item"><button type="button" class="page-link" data-go="1" aria-label="下一頁">' + icon('right') + '</button></li>' +
                    '</ul></nav></div>';
            // 查詢項目和公版的查詢區一樣是「名稱：輸入框」
            const query = box.querySelector('.sp-log-query');
            [{ key: 'who', name: '操作的人' }, { key: 'name', name: '哪一筆' }].forEach((one) => query.append(pair(one, one.key, 'log-' + one.key, '', [{ value: '', label: '全部' }],
                { hold: '全部', as: 'pick', search: true, find: '搜尋' + one.name, create: true, act: '找「{}」' })));
            // 下拉列這幾筆紀錄在這一格的值，同一個值只列一次；選著的值留著
            const near = (key, rows) => {
                const pick = query.querySelector('[data-key="' + key + '"]');
                pick.Fill([{ value: '', label: '全部' }, ...[...new Set([...rows.map((row) => String(row[key] ?? '').trim()), pick.value].filter((text) => text !== ''))].map((text) => ({ value: text, label: text }))]);
            };
            let at = 0;
            let timer = 0;
            // 照現在的條件拿第 at 頁，畫出來
            const draw = async () => {
                const got = (await call(urls.log, { kind: page.kind, ...read(query), skip: at * LOG_PAGE, take: LOG_PAGE })) || { rows: [], total: 0 };
                ['who', 'name'].forEach((key) => near(key, got.rows));
                box.querySelector('ul.list-unstyled').innerHTML = LogLines(got.rows, true);
                box.querySelector('.sp-groups').scrollTop = 0;
                box.querySelector('.sp-log-tally').textContent = got.total === 0 ? '共 0 筆' : '第 ' + (at * LOG_PAGE + 1) + ' 到 ' + (at * LOG_PAGE + got.rows.length) + ' 筆，共 ' + got.total + ' 筆';
                box.querySelector('[data-go="-1"]').disabled = at === 0;
                box.querySelector('[data-go="1"]').disabled = (at + 1) * LOG_PAGE >= got.total;
            };
            // 條件一選就從第一頁查；打字時停下來 300 毫秒，下拉換成含打的字的紀錄裡的值，注音還在選字時不換
            const typing = (event) => {
                if (!event.target.matches('.cbf-trigger') || event.isComposing) return;
                const key = event.target.closest('[data-key]').dataset.key;
                const text = event.target.value.trim();
                clearTimeout(timer);
                timer = setTimeout(async () => {
                    if (text === '') return;
                    const got = await call(urls.log, { kind: page.kind, [key]: text, skip: 0, take: NEAR });
                    if (got) near(key, got.rows);
                }, 300);
            };
            query.addEventListener('input', typing);
            query.addEventListener('compositionend', typing);
            query.addEventListener('change', (event) => {
                if (!event.target.closest('combo-field')) return;
                at = 0;
                draw();
            });
            box.addEventListener('click', (event) => {
                const go = event.target.closest('[data-go]');
                if (go) { at += Number(go.dataset.go); draw(); }
                if (event.target.closest('[data-act="close"]')) Shut();
            });
            draw();
            Slide(box, page.one + '的紀錄', document.getElementById('tools'));
            box.querySelector('[data-act="close"]').focus({ preventScroll: true });
        }

        // 表單：row 是要修改的那一筆，新增時是 null；many 是要一起改的那幾筆。最上面是名稱和按鈕，中間是欄位（一列 2 組），最下面是紅字的動作
        function Form(row, many) {
            // 改很多筆時只列很多筆可以一樣的欄位；建立後不能改的欄位新增時才有；只顯示的欄位修改時才有（照表單算出來的新增時也有）；這一筆才有的欄位照 when
            // 沒有「修改」的人：打開一筆，每一格只顯示；能用的功能照樣列出來、不能改（shut）
            const inputs = (row && !can('edit') ? fields.map((one) => (one.fixed ? one : { ...one, fixed: true, shut: one.kind === 'grants', need: false, tip: '' })) : fields).filter((one) => one.form !== false && (!one.when || one.when(row)) && (many ? one.carry && !one.once : one.once ? !row : !one.fixed || row || one.live));
            const typedIn = inputs.filter((one) => !one.fixed);
            const stored = typedIn.filter((one) => one.store !== false);
            // 一個欄位空著的值：好幾個值的是空的一串，開關是關著，其他是空的字
            const bare = (one) => (multi(one) || one.kind === 'rows' ? [] : one.kind === 'switch' ? false : '');
            // 改很多筆時每個欄位都是空的，空的就是不改；密碼、金鑰、權杖不放存好的值
            const start = typedIn.reduce((all, one) => ({ ...all, [vkey(one)]: !many && row && one.kind !== 'secret' ? raw(one, row) : !many && !row && one.first !== undefined ? one.first : bare(one) }), {});
            // 只顯示的欄位寫的字；欄位下面的說明
            const shownText = (one, typed) => (one.live ? one.live(typed, row) : text(one, row));
            const tipOf = (one, typed) => (typeof one.tip === 'function' ? one.tip(options, typed, row) : one.tip);
            const keep = [{ value: '', label: '不改', hint: '' }];
            // 一個欄位在表單現在的值底下的選項；改很多筆時下拉選單第一項是「不改」；有「沒有」那一項的排在最前面
            const offered = (one, typed) => {
                const list = choices(one, typed, row);
                const top = one.none && !many ? [{ value: '', label: one.none, hint: '' }] : [];
                return one.kind === 'pick' ? [...(many ? keep : top), ...list] : list;
            };
            const acts = row && !many && page.acts ? page.acts(row).filter((one) => can(one.key)) : [];
            const title = row ? row[page.name] : '';
            const form = document.createElement('form');
            form.className = 'd-flex flex-column h-100 sp-form';
            form.autocomplete = 'off';
            form.style.setProperty('--sp-name', span(inputs, true));
            // 紅字的動作（停用、刪除）在最下面那一列，其他動作在最上面那一列
            const atFoot = (one) => !one.look;
            const actButton = (one) => button(one.look || 'btn-outline-danger', one.icon, one.name, 'data-act="act" data-at="' + acts.indexOf(one) + '"');
            form.innerHTML =
                // 最上面那一列：左邊是名稱和一行字，右邊是對照、動作、「取消」「儲存」，緊接著排、一起靠右，放不下換到下一行也靠右；按了要確認的動作，確認蓋在這一列上面
                '<div class="flex-shrink-0 d-grid sp-form-top"><div class="offcanvas-header flex-shrink-0 py-2 border-bottom flex-wrap justify-content-end gap-2 sp-form-head"><h2 class="fs-body fw-semibold m-0">' + (many ? '一次改 ' + many.length + ' 筆' : row ? Way(row).name + ' ' + esc(title) : '新增' + page.one) + '</h2>' +
                    '<span class="sp-flag me-auto" role="status"></span>' +
                    // 對照旁邊的「帶入」選了對照才出現；改很多筆時沒有對照
                    (many || !MATCH || typedIn.length === 0 ? '' : '<div class="d-flex align-items-center gap-2 sp-ref"><label class="text-nowrap" for="refPick">對照</label>' + button('btn-outline-secondary', 'copy', '帶入', 'data-act="carry" hidden') + '</div>') +
                    // 這一筆的動作和「取消」「儲存」一起換行，「取消」「儲存」不分開；沒有可以改的欄位：只有「關閉」
                    '<span class="d-flex flex-wrap justify-content-end gap-2">' + acts.filter((one) => !atFoot(one)).map(actButton).join('') +
                    '<span class="d-flex gap-2">' +
                        '<button type="button" class="btn btn-outline-secondary" data-act="cancel">' + (typedIn.length > 0 ? '取消' : '關閉') + '</button>' +
                        (typedIn.length > 0 ? '<button type="submit" class="btn btn-primary d-inline-flex align-items-center gap-1 text-nowrap">' + icon('save') + '<span>' + (many ? '改這 ' + many.length + ' 筆' : '儲存') + '</span></button>' : '') +
                    '</span></span>' +
                '</div>' +
                // 最上面那一列的確認：跟那一列疊在同一格，至少跟那一列一樣高；比它高的時候這一格跟著變高，下面的表單往下移
                '<div class="offcanvas-header z-1 bg-body py-2 border-bottom d-none flex-wrap gap-2 sp-form-head sp-form-ask"></div></div>' +
                '<div class="offcanvas-body sp-groups"></div>' +
                // 最下面那一列：紅字的動作和一行字；按了，整列換成確認。沒有紅字的動作就沒有這一列
                (acts.some(atFoot) ? '<div class="flex-shrink-0 border-top px-3 py-2 d-flex flex-wrap align-items-center gap-2 sp-form-foot">' +
                    acts.filter(atFoot).map(actButton).join('') +
                    '<span class="sp-flag me-auto" role="status"></span>' +
                '</div>' +
                '<div class="flex-shrink-0 border-top px-3 py-2 d-none flex-wrap align-items-center gap-2 sp-form-ask"></div>' : '');
            const [top, body, foot, askLow] = form.children;
            const [head, askTop] = top.children;
            // 一次改很多筆：最上面列出勾的是哪幾筆（超過 5 筆只列前 5 筆），再一行說明怎麼填
            if (many) {
                const lead = document.createElement('div');
                lead.className = 'sp-lead';
                lead.innerHTML = '<p class="m-0 fw-medium">' + esc(many.slice(0, 5).map((one) => one[page.name]).join('、') + (many.length > 5 ? ' 等 ' + many.length + ' 筆' : '')) + '</p>' +
                    '<p class="m-0">要改哪個欄位就填哪個，填了的會寫進這 ' + many.length + ' 筆；寫「不改」的欄位，每一筆都維持原本的值</p>';
                body.append(lead);
            }
            // 欄位照組排：一組一塊，有組名的最上面寫組名和說明；沒寫組的排在最前面那一塊
            const sets = new Map();
            const setOf = (name) => {
                if (sets.has(name)) return sets.get(name);
                const set = document.createElement('fieldset');
                set.className = 'sp-group';
                set.innerHTML = (name ? '<legend>' + esc(name) + '<span class="sp-cap fw-normal ms-2" data-hint>' + esc((page.groups || {})[name] || '') + '</span></legend>' : '') +
                    '<div class="row row-cols-1 row-cols-lg-2 gx-3 gy-2 sp-fields"></div>';
                sets.set(name, set);
                body.append(set);
                return set;
            };
            inputs.forEach((one) => {
                const set = setOf(many ? '' : one.group || '');
                const as = one.fixed && !one.shut ? 'fixed' : ['pick', 'many', 'grants', 'switch', 'secret', 'rows', 'moment'].includes(one.kind) ? one.kind : one.lines ? 'area' : '';
                const box = pair(one, vkey(one), 'f-' + one.key, one.shut ? raw(one, row) : one.fixed ? shownText(one, start) : start[vkey(one)], (one.fixed && !one.shut) || as === 'rows' ? [] : offered(one, start),
                    { hold: many && as !== 'grants' ? '不改' : as === 'many' ? '加一個' : as === 'grants' ? '加功能' : as === 'pick' ? '選一個' : as === 'secret' ? (row && row[one.has] ? '已設定，要更換才填' : '') : one.hold || '', create: one.create && !many, as, need: one.need && !many, tip: many ? '' : tipOf(one, start), warn: Boolean(one.fixed && one.warn && row && one.warn(row)), mark: one.fixed && one.mark && row ? one.mark(row) : '' });
                if (one.shut) box.querySelector('.sp-grants').Lock(true);
                // 改很多筆時，能用的功能先收著，勾了「改這個欄位」才出現
                if (many && as === 'grants') {
                    const lock = document.createElement('label');
                    lock.className = 'form-check d-flex align-items-center gap-2 m-0 ps-0';
                    lock.innerHTML = '<input type="checkbox" class="form-check-input m-0" data-touch="' + vkey(one) + '"><span>改這個欄位</span>';
                    const inner = box.lastElementChild;
                    const hold = document.createElement('div');
                    hold.className = 'sp-many';
                    inner.before(hold);
                    hold.append(lock, inner);
                    inner.classList.add('d-none');
                    lock.firstElementChild.addEventListener('change', (event) => { event.stopPropagation(); inner.classList.toggle('d-none', !event.target.checked); });
                }
                // 一格：「名稱：控制項」，和對照那一筆在這個欄位的值；值排在右邊，窄螢幕時在下面一行、前面空出名稱的寬；沒選對照時不顯示
                const cell = document.createElement('div');
                cell.className = 'col d-flex flex-column flex-md-row gap-1 gap-md-3' + (one.wide || as === 'rows' ? ' w-100' : '');
                const other = document.createElement('div');
                other.className = 'col d-none align-items-center gap-2 sp-ref-val';
                other.innerHTML = '<span class="sp-name d-md-none"></span><span class="text-truncate" data-ref="' + one.key + '"></span>';
                // 同一列的兩格不一樣高時（一格有說明）每一格貼著上面排；窄螢幕一列一格，控制項佔滿整列
                box.classList.add('align-self-md-start');
                cell.append(box, other);
                set.lastElementChild.append(cell);
            });
            // 表單裡的值一改：照表單算的那幾格、照表單給的說明跟著換
            const follow = () => {
                const typed = read(form);
                inputs.filter((one) => one.fixed && one.live).forEach((one) => { form.querySelector('#f-' + one.key).textContent = one.live(typed, row) || '—'; });
                inputs.filter((one) => typeof one.tip === 'function' && !many).forEach((one) => Tip(form.querySelector('.sp-pair[data-field="' + vkey(one) + '"]'), one.tip(options, typed, row)));
            };
            // 面板開著時換成這一筆現在的樣子：只顯示的那幾格換字，其他的不動
            const renew = async () => {
                await Again();
                const now = await Now(row.id);
                if (now) inputs.filter((one) => one.fixed && !one.shut).forEach((one) => { const words = one.live ? one.live(read(form), now) : text(one, now); form.querySelector('#f-' + one.key).innerHTML = one.mark && one.mark(now) ? Mark(one.mark(now), esc(words)) : esc(words || '—'); });
                return now;
            };
            form.addEventListener('input', follow);
            form.addEventListener('change', follow);
            // 這一筆的紀錄：表單最下面，新的在上面；先拿最新的 5 筆，還有更早的就寫共幾筆，按「更早的紀錄」再拿 5 筆
            if (row && !many) {
                const log = document.createElement('fieldset');
                log.className = 'sp-group';
                log.innerHTML = '<legend>紀錄</legend><ul class="list-unstyled m-0"></ul>' +
                    '<div class="d-flex align-items-center gap-2 sp-cap sp-log-more d-none"><span></span><button type="button" class="btn btn-link p-0">更早的紀錄</button></div>';
                const list = log.querySelector('ul');
                const more = async () => {
                    const got = (await call(urls.log, { kind: page.kind, no: String(row[page.no]), skip: list.querySelectorAll('.sp-log').length, take: LOG_FEW })) || { rows: [], total: 0 };
                    list.insertAdjacentHTML('beforeend', list.children.length === 0 ? LogLines(got.rows, false) : got.rows.map((one) => LogLine(one, false)).join(''));
                    const seen = list.querySelectorAll('.sp-log').length;
                    log.querySelector('.sp-log-more').classList.toggle('d-none', seen >= got.total);
                    log.querySelector('.sp-log-more span').textContent = '共 ' + got.total + ' 筆，顯示最新的 ' + seen + ' 筆';
                };
                log.querySelector('.sp-log-more button').addEventListener('click', more);
                more();
                body.append(log);
            }

            // 面板最上面那一列的那一行字；action 是字後面的一顆連結（例：復原）；low 是寫在最下面那一列
            const flag = (words, look, action, low) => {
                const at = (low ? foot : head).querySelector('.sp-flag');
                at.className = 'sp-flag me-auto ' + (look || '');
                at.textContent = words;
                if (!action) return;
                const link = document.createElement('button');
                link.type = 'button';
                link.className = 'btn btn-link p-0 ms-2 align-baseline';
                link.textContent = action.name;
                link.addEventListener('click', action.run);
                at.append(link);
            };
            const box = (key) => form.querySelector('[data-key="' + key + '"]');
            // 把一組值放進表單：照欄位的順序放，下拉選單先照前面已經放好的值重列選項（例：先放部門，角色才列得出那個部門的）
            const put = (values) => typedIn.filter((one) => vkey(one) in values).forEach((one) => {
                const at = box(vkey(one));
                if (at.Fill) at.Fill(offered(one, read(form)));
                at.value = values[vkey(one)];
            });

            // 上次改過還沒存的內容：放回表單，最上面寫出來；「還原」回到資料原本的值
            form.Draft = (values, origin) => {
                put(values);
                const strip = document.createElement('div');
                strip.className = 'sp-draft d-flex align-items-center gap-2';
                strip.innerHTML = '<span>這是上次沒存的內容</span><button type="button" class="btn btn-link p-0">還原</button>';
                strip.querySelector('button').addEventListener('click', () => { put(origin); strip.remove(); });
                body.prepend(strip);
            };

            // 對照：先列畫面上這一頁的其他每一筆；打字時跟站台找名稱對得上的。選了一筆，它每個欄位的值排在表單同一個欄位的右邊，表單裡填的字不動
            const hint = fields.find((one) => one.kind === 'pick' && one.form !== false);
            const others = new Map();
            const ref = document.createElement('combo-field');
            const other = () => others.get(ref.value);
            const offer = (rows) => {
                const now = ref.value;
                rows.filter((one) => !row || one.id !== row.id).forEach((one) => others.set(String(one.id), one));
                ref.Fill([{ value: '', label: '不對照', hint: '' }, ...[...others.values()].map((one) => ({ value: String(one.id), label: one[page.name], hint: hint ? text(hint, one) : '' }))]);
                ref.value = now || '';
            };
            if (!many && MATCH && typedIn.length > 0) {
                ref.id = 'ref';
                ref.setAttribute('label', '對照');
                ref.setAttribute('fid', 'refPick');
                ref.setAttribute('empty', '不對照');
                ref.setAttribute('placeholder', '打名稱找');
                form.querySelector('.sp-ref label').after(ref);
                offer(data.rows);
                let seeking = 0;
                ref.addEventListener('input', (event) => {
                    if (!event.target.matches('.cbf-type') || event.isComposing) return;
                    clearTimeout(seeking);
                    const typed = event.target.value.trim();
                    seeking = setTimeout(async () => {
                        if (typed === '') return;
                        const got = await call(urls.list, { kind: page.kind, start: 0, length: NEAR, has: { [page.name]: typed }, is: {} });
                        if (got) got.rows.filter((one) => !row || one.id !== row.id).forEach((one) => others.set(String(one.id), one));
                    }, 300);
                });
                ref.addEventListener('change', (event) => {
                    event.stopPropagation();
                    const on = Boolean(other());
                    form.classList.toggle('sp-refon', on);
                    form.querySelector('[data-act="carry"]').hidden = !on;
                    // 選了對照：表單一列 1 組，右邊那一半給對照的值
                    form.querySelectorAll('.sp-fields').forEach((one) => one.classList.toggle('row-cols-lg-2', !on));
                    form.querySelectorAll('.sp-ref-val').forEach((one) => { one.classList.toggle('d-none', !on); one.classList.toggle('d-flex', on); });
                    form.querySelectorAll('[data-ref]').forEach((one) => {
                        const words = other() ? text(by(one.dataset.ref), other()) || '—' : '';
                        one.textContent = words;
                        one.title = words;
                    });
                });
            }

            // 面板最上面那一列列出還有紅框的欄位名稱；都沒有了就清掉
            const owe = () => {
                const left = typedIn.filter((one) => box(vkey(one)).closest('.sp-pair').classList.contains('sp-bad'));
                flag(left.length > 0 ? '要填：' + left.map((one) => one.name).join('、') : '', left.length > 0 ? 'sp-warn' : '');
            };
            // 必填沒填被標紅框的欄位：填了就拿掉紅框，最上面那行字跟著少一個
            const mend = (event) => {
                const at = event.target.closest('.sp-pair');
                if (!at || !at.classList.contains('sp-bad') || none(read(at)[at.dataset.field])) return;
                at.classList.remove('sp-bad');
                owe();
            };
            form.addEventListener('input', mend);
            form.addEventListener('change', mend);

            // 選了下拉選單：打的是新的一項就當場新增；要清掉的欄位清掉；選了它就知道的別的欄位帶出來；其他欄位的選項照現在的值重列
            form.addEventListener('change', async (event) => {
                const field = typedIn.find((one) => vkey(one) === (event.target.dataset || {}).key && one.kind === 'pick');
                if (!field) return;
                const typed = read(form);
                const value = typed[vkey(field)];
                if (field.create && !many && value !== '' && !choices(field, typed, row).some((one) => one.value === value)) {
                    const made = await field.make(value, typed);
                    if (!made.why) await Refresh();
                    box(vkey(field)).Fill(offered(field, typed));
                    box(vkey(field)).value = made.why ? '' : made.value;
                    flag(made.why || '已新增' + field.name + '「' + value + '」', made.why ? 'sp-warn' : 'sp-done');
                }
                (field.resets || []).filter((key) => box(key)).forEach((key) => { box(key).value = Array.isArray(box(key).value) ? [] : ''; });
                const known = field.sets ? field.sets(read(form)[vkey(field)], options) : {};
                const told = Object.keys(known).filter((key) => box(key) && known[key]);
                told.forEach((key) => { box(key).value = known[key]; box(key).closest('.sp-pair').classList.remove('sp-bad'); });
                if (told.length > 0 && form.querySelector('.sp-flag').textContent.startsWith('要填：')) owe();
                const now = read(form);
                typedIn.filter((one) => one.items && vkey(one) !== vkey(field) && box(vkey(one)).Fill).forEach((one) => {
                    const held = box(vkey(one)).value;
                    box(vkey(one)).Fill(offered(one, now));
                    if (!Array.isArray(held)) box(vkey(one)).value = held;
                });
            });

            // 一列換成確認，或換回來：low 是最下面那一列，不是就是最上面那一列；最上面那一列被確認蓋著的時候看不到、按不到
            const turn = (on, low) => {
                const [line, ask] = low ? [foot, askLow] : [head, askTop];
                line.classList.toggle('invisible', on && !low);
                line.classList.toggle('d-none', on && Boolean(low));
                line.classList.toggle('d-flex', !on && Boolean(low));
                ask.classList.toggle('d-none', !on);
                ask.classList.toggle('d-flex', on);
                if (!on) ask.replaceChildren();
            };
            // 對這一筆做一件事（keep 的先存表單）：做不成，原因寫在那顆按鈕所在的那一列
            const run = async (act, more) => {
                const typed = read(form);
                if (act.keep && JSON.stringify(typed) !== sheet.start) {
                    const kept = (await call(urls.save, { kind: page.kind, rows: [{ id: row.id, ...Object.fromEntries(stored.map((one) => [vkey(one), typed[vkey(one)]])) }] })) || lost;
                    if (kept.kind !== 'success') { turn(false, atFoot(act)); flag(kept.message, 'sp-warn', null, atFoot(act)); return null; }
                    sheet.start = JSON.stringify(typed);
                }
                const answer = (await call(urls.act, { kind: page.kind, id: String(row.id), action: act.key, ...more })) || lost;
                if (answer.kind !== 'success') { turn(false, atFoot(act)); flag(answer.message, 'sp-warn', null, atFoot(act)); return null; }
                return answer;
            };
            // 做成了：面板收起、資料表停在那一筆；能復原的，資料表上面多一顆「復原」，10 秒內按了就回來
            const finish = async (act, answer) => {
                view.picked.delete(row.id);
                if (act.stay) { await Stay(row.id, answer.message); return; }
                Shut(true);
                await Done(act.gone ? 0 : row.id, answer.message, act.type === 'undo' ? async () => {
                    const back = (await call(urls.act, { kind: page.kind, id: String(row.id), action: 'restore' })) || lost;
                    if (back.kind !== 'success') { Note(back.message, null, 'sp-warn'); return; }
                    await Done(row.id, back.message);
                } : null);
            };
            const ways = {
                go: async (act) => { const answer = await run(act, {}); if (answer) await finish(act, answer); },
                undo: async (act) => { const answer = await run(act, {}); if (answer) await finish(act, answer); },
                // 再確認一次就做：左邊寫會發生什麼，右邊「取消」和動作，放得下就排同一行、這一列不變高，放不下時兩顆按鈕一起換到下一行靠右；不用打名稱；打開時游標在「取消」上，連按兩下 Enter 不會就做下去
                sure: (act) => {
                    const ask = atFoot(act) ? askLow : askTop;
                    const swap = (on) => turn(on, atFoot(act));
                    ask.innerHTML = '<span>' + esc(act.name + ' ' + title + '：' + act.warn) + '</span>' +
                        '<span class="d-flex gap-2 ms-auto"><button type="button" class="btn btn-outline-secondary" data-ask="no">取消</button>' + button('btn-primary', act.icon, act.name, 'data-ask="yes"') + '</span>';
                    swap(true);
                    ask.querySelector('[data-ask="no"]').addEventListener('click', () => swap(false));
                    ask.querySelector('[data-ask="yes"]').addEventListener('click', async () => { const answer = await run(act, {}); if (answer) await finish(act, answer); });
                    ask.querySelector('[data-ask="no"]').focus();
                },
                // 要確認的：寫會發生什麼，打出它的名稱才能按
                ask: (act) => {
                    const ask = atFoot(act) ? askLow : askTop;
                    const swap = (on) => turn(on, atFoot(act));
                    ask.innerHTML = '<span class="sp-warn w-100">' + esc(act.name + ' ' + title + '：' + act.warn + '。打出「' + title + '」才能' + act.name) + '</span>' +
                        '<input type="text" class="form-control w-auto flex-grow-1" aria-label="打出名稱" autocomplete="off">' +
                        '<button type="button" class="btn btn-outline-secondary" data-ask="no">取消</button>' +
                        button('btn-outline-danger', act.icon, act.name, 'data-ask="yes" disabled');
                    swap(true);
                    const typed = ask.querySelector('input');
                    typed.addEventListener('input', () => { ask.querySelector('[data-ask="yes"]').disabled = typed.value.trim() !== title; });
                    typed.addEventListener('keydown', (event) => { if (event.key === 'Enter') event.preventDefault(); });
                    ask.querySelector('[data-ask="no"]').addEventListener('click', () => swap(false));
                    ask.querySelector('[data-ask="yes"]').addEventListener('click', async () => { const answer = await run(act, { name: typed.value.trim() }); if (answer) await finish(act, answer); });
                    typed.focus();
                },
                // 發一組只顯示一次的碼：先選到期時間（不選就不會過期），發了之後寫在這一列，旁邊「複製」
                code: (act) => {
                    const ask = atFoot(act) ? askLow : askTop;
                    const swap = (on) => turn(on, atFoot(act));
                    ask.innerHTML = '<span class="text-nowrap">到期時間</span><date-time-field name="expires"></date-time-field><span class="sp-cap me-auto">不選就不會過期</span>' +
                        '<span class="d-flex gap-2 ms-auto"><button type="button" class="btn btn-outline-secondary" data-ask="no">取消</button>' + button('btn-primary', act.icon, act.name, 'data-ask="yes"') + '</span>';
                    swap(true);
                    ask.querySelector('[data-ask="no"]').addEventListener('click', () => swap(false));
                    ask.querySelector('[data-ask="yes"]').addEventListener('click', async () => {
                        const due = ask.querySelector('date-time-field').value;
                        const answer = await run(act, { expires: due ? new Date(due).toISOString() : null });
                        if (!answer) return;
                        ask.innerHTML = '<span class="text-nowrap">' + esc(answer.message) + '</span><code class="fs-body user-select-all">' + esc(answer.secret) + '</code>' +
                            button('btn-outline-secondary', 'copy', '複製', 'data-ask="copy"') + '<span class="sp-cap me-auto">只顯示這一次</span>' +
                            '<button type="button" class="btn btn-outline-secondary" data-ask="no">關閉</button>';
                        ask.querySelector('[data-ask="copy"]').addEventListener('click', (click) => { const label = click.currentTarget.lastElementChild; navigator.clipboard.writeText(answer.secret).then(() => { label.textContent = '已複製'; }); });
                        ask.querySelector('[data-ask="no"]').addEventListener('click', () => swap(false));
                    });
                }
            };

            form.addEventListener('click', (event) => {
                // 只顯示的值旁邊的「複製」：複製好，按鈕上的字換成「已複製」
                const copy = event.target.closest('[data-copy]');
                if (copy) navigator.clipboard.writeText(form.querySelector('#' + copy.dataset.copy).textContent).then(() => { copy.lastElementChild.textContent = '已複製'; });
                const act = (event.target.closest('[data-act]') || { dataset: {} }).dataset;
                ({
                    cancel: () => Shut(),
                    // 帶入：很多筆可以一樣的欄位裡還空著的，填成對照那一筆的值；帶入之後可以復原
                    carry: () => {
                        const before = read(form);
                        const take = typedIn.filter((one) => one.carry && none(before[vkey(one)]) && !none(raw(one, other())));
                        put(Object.fromEntries(take.map((one) => [vkey(one), raw(one, other())])));
                        take.forEach((one) => box(vkey(one)).closest('.sp-pair').classList.remove('sp-bad'));
                        flag(take.length > 0 ? '已帶入 ' + take.length + ' 個欄位' : '沒有可以帶入的欄位', 'sp-done', take.length > 0 ? { name: '復原', run: () => { put(Object.fromEntries(take.map((one) => [vkey(one), before[vkey(one)]]))); flag('', ''); } } : null);
                    },
                    act: () => { flag('', ''); if (foot) flag('', '', null, true); ways[acts[act.at].type](acts[act.at]); }
                })[act.act]?.();
            });

            // 儲存：必填沒填的全部標紅框、最上面那一列一次列出來，不儲存；填好了送給站台，寫不成的原因寫在最上面那一列、填的值留著；寫成了資料表停在那一筆
            form.addEventListener('submit', async (event) => {
                event.preventDefault();
                const typed = read(form);
                const missing = typedIn.filter((one) => one.need && !many && none(typed[vkey(one)]));
                form.querySelectorAll('.sp-pair').forEach((one) => one.classList.toggle('sp-bad', missing.some((each) => vkey(each) === one.dataset.field)));
                if (missing.length > 0) {
                    owe();
                    form.querySelector('#f-' + missing[0].key)?.focus();
                    return;
                }
                // 送給站台：回應回來之前儲存鈕轉圈，再按不送
                window.Sending(form, true, event.submitter);
                try {
                    const send = (rows) => call(urls.save, { kind: page.kind, rows }).then((answer) => answer || lost);
                    // 改很多筆：有填的欄位才改，一次存進勾的每一筆；存完可以復原
                    if (many) {
                        const touched = (one) => (one.kind === 'grants' ? form.querySelector('[data-touch="' + vkey(one) + '"]').checked : !none(typed[vkey(one)]));
                        const filled = stored.filter(touched);
                        // 只填了不存的欄位（例：只選了部門）：它只用來挑別的欄位
                        const helpers = typedIn.filter((one) => one.store === false && touched(one));
                        if (filled.length === 0) { flag('還沒有填要改的欄位' + (helpers.length > 0 ? '（' + helpers.map((one) => one.name).join('、') + '只用來挑選，要再選下一格）' : ''), 'sp-warn'); return; }
                        const values = Object.fromEntries(filled.map((one) => [vkey(one), typed[vkey(one)]]));
                        const before = many.map((one) => ({ id: one.id, ...Object.fromEntries(filled.map((field) => [vkey(field), raw(field, one)])) }));
                        const answer = await send(many.map((one) => ({ id: one.id, ...values })));
                        if (answer.kind !== 'success') { flag(answer.message, 'sp-warn'); return; }
                        view.picked.clear();
                        Shut(true);
                        await Done(0, '已修改 ' + many.length + ' 筆', async () => {
                            const back = await send(before);
                            if (back.kind !== 'success') { Note(back.message, null, 'sp-warn'); return; }
                            await Done(0, '已復原 ' + many.length + ' 筆');
                        });
                        return;
                    }
                    if (row && JSON.stringify(typed) === sheet.start) { Shut(true); Note('沒有改動 ' + title); Back(row.id); return; }
                    const answer = await send([{ id: row ? row.id : 0, ...Object.fromEntries(stored.map((one) => [vkey(one), typed[vkey(one)]])) }]);
                    if (answer.kind !== 'success') { flag(answer.message, 'sp-warn'); return; }
                    Shut(true);
                    await Done(answer.id, (row ? '已儲存 ' : '已新增 ') + (answer.name || typed[page.name] || title));
                } finally {
                    window.Sending(form, false);
                }
            });
            // 這一頁自己才有的事（例：用填的權杖跟站台要下拉選單的選項）
            // hint 換掉一組名稱旁邊的說明（例：選項讀不到的原因）
            const caption = (name, words, look) => { const at = setOf(name).querySelector('[data-hint]'); at.textContent = words; at.className = 'fw-normal ms-2 ' + (look || 'sp-cap'); };
            if (page.wire) page.wire({ row, many, form, call, flag, again: (words) => Stay(row.id, words), renew, hint: caption, read: () => read(form), box, fill: (key, items) => { const at = box(key); const held = at.value; at.Fill(items); at.value = held; } });
            return form;
        }

        // 匯出：查出來的每一筆（照現在的排序），欄位和順序照畫面上顯示的，第一列是欄名；一次跟站台要一段，要完存成 CSV 檔
        // 開頭是 = + - @ 的字前面加一個單引號，Excel 打開時不會當成公式
        async function Export() {
            const cell = (words) => '"' + String(words).replace(/^([=+\-@])/, "'$1").replace(/"/g, '""') + '"';
            const cols = shown();
            const rows = [];
            for (let start = 0; start === rows.length && start < Math.max(data.total, 1); start += CHUNK) {
                const got = await call(urls.list, { kind: page.kind, start, length: CHUNK, sort: view.sort ? view.sort.key : null, desc: Boolean(view.sort && view.sort.desc), ...terms() });
                if (!got) { Note(lost.message, null, 'sp-warn'); return; }
                rows.push(...got.rows);
            }
            const link = document.createElement('a');
            link.href = URL.createObjectURL(new Blob(['﻿' + [cols.map((one) => cell(one.name)), ...rows.map((row) => cols.map((one) => cell(text(one, row))))].map((line) => line.join(',')).join('\r\n')], { type: 'text/csv' }));
            link.download = page.one + '清單.csv';
            link.click();
            URL.revokeObjectURL(link.href);
            Note('已匯出 ' + rows.length + ' 筆：' + link.download);
        }

        // 欄位設定放不下時只有欄位那一段上下捲：選單開在「工具」上面或下面比較大的那一邊，欄位那一段最高到那一邊的視窗邊，扣掉它上面的欄名列和下面的「凍結標題列」「全部欄寬」；最少 120
        function Room() {
            const list = document.getElementById('cols');
            const settings = document.getElementById('colPanel');
            if (!list || settings.hidden) return;
            const rest = settings.offsetHeight - list.offsetHeight;
            const tool = document.getElementById('tools').getBoundingClientRect();
            list.style.maxHeight = Math.max(Math.max(window.innerHeight - tool.bottom, tool.top) - rest - 24, 120) + 'px';
        }

        // 欄位設定：一個欄位一列，拖曳的把手、勾選顯示、凍結；重畫之後停在原本捲到的位置
        function Cols() {
            const list = document.getElementById('cols');
            const kept = list.scrollTop;
            list.innerHTML = view.order.map((key) => '<li class="sp-col" draggable="true" data-key="' + key + '"><span class="sp-grip d-flex" title="拖曳改順序">' + icon('grip') + '</span>' +
                '<div class="form-check m-0 me-auto"><input class="form-check-input" type="checkbox" id="c-' + key + '"' + (off(key) ? '' : ' checked') + '><label class="form-check-label" for="c-' + key + '">' + esc(by(key).name) + '</label></div>' +
                '<button type="button" class="btn btn-sm sp-ice d-flex" aria-label="凍結 ' + esc(by(key).name) + '" aria-pressed="' + view.frozen.has(key) + '">' + icon('snow') + '</button></li>').join('');
            list.scrollTop = kept;
            document.getElementById('headFix').checked = view.head;
            document.querySelectorAll('[data-width]').forEach((one) => one.classList.toggle('active', one.dataset.width === 'auto' && Object.keys(view.colW).length === 0));
        }

        // ── 操作 ──────────────────────────────────────────────
        // 查詢項目選了就查（在下面的 change）；打字找的欄位打字時停下來 300 毫秒，下拉換成資料裡含打的字的值，注音還在選字時不換
        const typing = (event) => {
            if (!event.target.matches('#query .cbf-trigger') || event.isComposing) return;
            const one = typedFind.find((each) => qkey(each) === event.target.closest('[data-key]').dataset.key);
            if (!one) return;
            const text = event.target.value.trim();
            clearTimeout(queryTimer);
            queryTimer = setTimeout(async () => {
                if (text === '') return;
                const got = await call(urls.list, { kind: page.kind, start: 0, length: NEAR, has: { [one.key]: one.kind === 'count' ? text.replace(/\D/g, '') || text : text }, is: {} });
                if (got) Near(one, got.rows);
            }, 300);
        };
        root.addEventListener('input', typing);
        root.addEventListener('compositionend', typing);
        root.addEventListener('submit', (event) => { if (event.target.id === 'query') event.preventDefault(); });

        root.addEventListener('click', (event) => {
            const hit = (pick) => event.target.closest(pick);
            // 「新增」、某一列的「修改」、勾了幾筆的「一次改這 N 筆」：表單開在右邊的面板
            if (hit('#add')) Open(null);
            if (hit('#grid button[data-act="edit"]')) Open(table.row(hit('tr')).data());
            if (hit('#bulkEdit')) Open(null, [...view.picked.values()]);
            if (hit('#moreBtn')) { view.more = !view.more; More(); }
            // 「清除條件」：每個查詢項目清空，照沒有條件查
            if (hit('#clear')) { document.querySelectorAll('#query [data-key]').forEach((one) => { one.value = ''; }); Query(); }
            // 「工具」選單：「欄位…」把選單換成欄位設定；「匯出」存成 CSV 檔；「紀錄…」在面板列出這一頁的紀錄
            const menu = () => bootstrap.Dropdown.getOrCreateInstance(document.getElementById('tools'));
            if (hit('[data-tool="cols"]')) { document.getElementById('toolList').hidden = true; document.getElementById('colPanel').hidden = false; Room(); menu().update(); }
            if (hit('[data-tool="export"]')) { menu().hide(); Export(); }
            if (hit('[data-tool="log"]')) { menu().hide(); OpenLog(); }
            if (hit('.sp-ice') && hit('.sp-col')) { flip(view.frozen, hit('.sp-col').dataset.key); Keep(); Cols(); Grid(); }
            // 全部欄寬：平均分配是每一欄一樣寬、剛好佔滿；自動調整是回到資料表自己排
            if (hit('[data-width]')) {
                const each = Math.max(64, Math.floor((document.getElementById('grid').parentElement.clientWidth - 44 * LEAD - 96) / shown().length));
                view.colW = hit('[data-width]').dataset.width === 'even' ? Object.fromEntries(shown().map((one) => [one.key, each])) : {};
                Keep();
                Grid();
            }
        });

        root.addEventListener('change', (event) => {
            // 查詢區的下拉選單選了就查
            if (event.target.closest('#query combo-field')) Query();
            // 勾一筆；表頭的勾是這一頁全勾或全不勾
            if (event.target.matches('[data-pick]')) {
                const row = table.row(event.target.closest('tr')).data();
                if (view.picked.has(row.id)) view.picked.delete(row.id); else view.picked.set(row.id, row);
                Ticks();
            }
            if (event.target.id === 'pickAll') {
                data.rows.forEach((one) => { if (event.target.checked) view.picked.set(one.id, one); else view.picked.delete(one.id); });
                Ticks();
            }
            if (event.target.closest('#cols')) {
                const key = event.target.closest('.sp-col').dataset.key;
                // 只剩一欄顯示時，那一欄不能取消
                if (!event.target.checked && shown().length === 1) { event.target.checked = true; return; }
                view.hidden[event.target.checked ? 'delete' : 'add'](key);
                view.kept[event.target.checked ? 'add' : 'delete'](key);
                Keep();
                Grid();
            }
            if (event.target.id === 'headFix') { view.head = event.target.checked; Keep(); Grid(); }
            // 每頁幾筆：換了就從第一頁開始
            if (event.target.id === 'len') { view.len = Number(event.target.value) || view.len; view.at = 0; Keep(); Load(); }
        });

        // 拖曳改順序：欄位設定裡拖到哪一列上面放開，就排到那一列前面；表頭拖欄名到另一欄上面放開，往右拖排到它後面、往左拖排到它前面
        let dragged = '';
        const spots = '.sp-col, #grid thead th[data-key]';
        root.addEventListener('dragstart', (event) => { dragged = (event.target.closest(spots) || { dataset: {} }).dataset.key || ''; });
        root.addEventListener('dragover', (event) => {
            const over = event.target.closest(spots);
            if (!dragged || !over) return;
            event.preventDefault();
            document.querySelectorAll(spots).forEach((one) => one.classList.toggle('sp-over', one === over));
        });
        root.addEventListener('drop', (event) => {
            const over = event.target.closest(spots);
            if (!dragged || !over) return;
            event.preventDefault();
            const rest = view.order.filter((key) => key !== dragged);
            const after = over.matches('th') && view.order.indexOf(dragged) < view.order.indexOf(over.dataset.key) ? 1 : 0;
            rest.splice(rest.indexOf(over.dataset.key) + after, 0, dragged);
            view.order = over.dataset.key === dragged ? view.order : rest;
            dragged = '';
            Keep();
            Cols();
            Grid();
        });
        root.addEventListener('dragend', () => { dragged = ''; document.querySelectorAll(spots).forEach((one) => one.classList.remove('sp-over')); });

        // 表頭右邊那條線：拖了調那一欄的寬；點兩下調到剛好放得下那一欄最長的字
        root.addEventListener('mousedown', (event) => {
            const grip = event.target.closest('.sp-size');
            if (!grip) return;
            event.preventDefault();
            Pin();
            const key = grip.parentElement.dataset.key;
            const from = event.clientX;
            const start = view.colW[key];
            const move = (now) => { view.colW[key] = Math.max(48, Math.round(start + now.clientX - from)); Stick(); };
            const up = () => { document.removeEventListener('mousemove', move); document.removeEventListener('mouseup', up); Keep(); Cols(); };
            document.addEventListener('mousemove', move);
            document.addEventListener('mouseup', up);
        });
        root.addEventListener('dblclick', (event) => {
            const grip = event.target.closest('.sp-size');
            if (!grip) return;
            Pin();
            view.colW[grip.parentElement.dataset.key] = Fit(by(grip.parentElement.dataset.key));
            Keep();
            Stick();
            Cols();
        });

        // 「工具」選單收起來之後，下次打開先看到選單
        root.addEventListener('hidden.bs.dropdown', () => { document.getElementById('toolList').hidden = false; document.getElementById('colPanel').hidden = true; });

        // 畫面寬度變了：重算要藏哪幾欄
        window.addEventListener('resize', () => {
            if (!table) return;
            edge();
            const wide = document.getElementById('grid').parentElement.clientWidth;
            if (wide !== width) Grid(); else Stick();
            Room();
        });

        // 打開頁面：選項到了畫外框，再要第一頁資料
        offer().then((got) => {
            options = got || {};
            Show();
            return Load();
        });
    }

    return { Start };
})();
