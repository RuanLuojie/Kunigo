'use strict';

// Messenger.js｜通訊：跟同事傳訊息，跟自己的對話當備忘錄用
//
// 畫面都是站台畫的：頁面只有外框和空的容器，清單、一個對話、文件、釘選、對話框裡的每一列各是一支部分視圖，打開後和之後換內容都跟站台要同一支。這裡只做十一件事：
//   1. 跟站台要每一塊的內容放進去；要不到時原本的留著，打字框上面那一行寫連不上
//   2. 清單：邊打邊找、「工具」選單換顯示的種類、點一個對話打開；新訊息的對話框勾同事，勾一個開跟他的對話，勾兩個以上建群組
//   3. 打字框：Enter 送出、Shift+Enter 換行（觸控的 Enter 是換行）；表情放進游標的位置；附上、貼上、拖進來的檔案先排在字的上面（合計最多 20MB），送出時一個檔一則；送出中轉圈
//   4. 一則訊息的動作：回覆、轉發（對話框選對話）、釘選、複製文字、修改、刪除（10 秒內可以復原）；點一則，右上角那一排出現
//   5. 打字框上面那一行：正在回覆、正在修改（右邊取消），或剛做了什麼（刪除時右邊復原）
//   6. 工具欄：鑰匙、文件、釘選，按哪一個底下換成它；收起、展開回到上一次看的工具
//   7. 鑰匙：保險箱在這台瀏覽器用鑰匙解開（PBKDF2-SHA256 推出金鑰，AES-256-CBC 解），鑰匙和解開的內容都不送出去；還沒有保險箱時設定鑰匙建一個；
//      新增、編輯（點名稱）一組帳密，工具欄換成表單；表單最下面左邊刪除（10 秒內可以復原）；在這台瀏覽器鎖好才送出去；
//      一組帳密可以登入（開那一組的網址）、複製帳號、複製密碼、傳到這個對話（密碼由站台用自己的鑰匙鎖住才存）
//   8. 文件：找圖片、文件，點一段看全部；點一個、點一則釘選，對話捲到那一則、那一則亮著
//   9. 傳來的帳密：按了才跟站台要帳號、密碼，複製的那一顆換成打勾 2 秒
//  10. 窄螢幕一次只看一欄：一打開是清單，點對話換成對話，展開工具欄只看工具欄
//  11. 別人做的事不用重新整理：站台推來哪一個對話變了（Server-Sent Events），跟每個對話的版本比過，變了才重畫清單、正在看的對話；
//      斷線了瀏覽器自己接回、接回時整個比一次；沒接上時每 10 秒、接著時每 60 秒也自己比一次
//
// 標記上的約定：
//   #msBox 框：data-me 是跟自己的對話；data-keyed 是有沒有保險箱；data-rooms、data-talk、data-pins、data-files、data-targets、data-secret、data-vault、data-send、data-attach、data-card、data-forward、
//     data-edit、data-delete、data-restore、data-pin、data-unpin、data-group、data-marks、data-stream、data-vault-create、data-vault-save、data-vault-remove、data-vault-restore
//     是那件事的網址；data-lost 是連不上時寫的那一句
//   #msDo 只帶著防偽欄位，要送給站台的事都用它送
//   清單、轉發的每一列 data-room 是對話的代號（p 加帳號編號、g 加群組編號）；新訊息每一列的勾選方塊 data-peer 是帳號編號
//   #msWho（_Talk）的 data-room 是現在的對話、data-hint 是輸入框空的時候寫的字、data-closed 是不能再傳、data-found 是找不找得到這個對話
//   一則訊息 .ms-msg：data-msg 是編號、data-type 種類、data-text 複製和修改用的字、data-who 傳的人；裡面 data-act 的是要對它做的事
//   工具欄最上面 data-gear 的是工具（key、file、pin）；data-jump 的是捲到那一則；data-shelf 的是文件的一段；data-unpin 的是取消釘選
(function () {
    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const box = One('#msBox');
    const side = One('#msSide');
    const talk = One('#msTalk');
    const tool = One('#msTool');
    const rows = One('#msRows');
    const body = One('#msTalkBody');
    const note = One('#msNote');
    const sendBtn = One('#msSendBtn');
    const bar = One('#msBar');
    const token = One('#msDo');
    const emoji = One('#msEmoji');
    const file = One('#msFile');
    const pick = One('#msPick');
    const fresh = One('#msNew');
    const login = One('#FormDataLogin');
    const touch = () => window.matchMedia('(pointer: coarse)').matches;
    const Most = 20 * 1048576;
    const turns = new WeakMap();
    const wide = () => window.matchMedia('(min-width: 992px)').matches;
    const looks = ['d-flex', 'd-none', 'd-md-flex', 'd-lg-flex', 'd-inline-flex', 'd-lg-inline-flex', 'd-lg-none'];

    // 現在的樣子：room 中間的對話；kind 清單顯示的種類；pane 窄螢幕看哪一欄；gear 工具欄開著的工具（空的是收起來），last 上一次開的；
    // mode 打字框在做什麼（reply 回覆、edit 修改哪一則）；picked 加上去還沒送的檔案；look、shelf 文件的搜尋和點開的那一段；
    // vault 保險箱解開的每一組（null 是鎖著），key 解開它的金鑰，keyed 有沒有保險箱，form 工具欄換成新增、編輯帳密的表單，editing 正在編輯的那一組（0 是新增），gone 剛刪的那一組；
    // chosen 新訊息勾的人；moving 正在轉發的那一則；undo 復原要做的事；sending 還在送的件數；seen 每個對話上一次看到的版本
    const now = { room: box.dataset.me, kind: 'all', pane: 'list', gear: 'key', last: 'key', mode: { kind: '', id: 0 }, picked: [], look: '', shelf: '', vault: null, key: null,
        keyed: box.dataset.keyed === 'true', form: false, editing: 0, gone: null, chosen: [], moving: 0, undo: null, sending: 0, seen: null };
    let goneTimer = 0;
    let syncing = null;
    let again = false;
    let synced = 0;
    let queue = Promise.resolve();
    let stream = null;
    let calmTimer = 0;
    let findTimer = 0;
    let lookTimer = 0;
    let whomTimer = 0;
    let toTimer = 0;
    let hand = '';

    // 打字框上面那一行：正在回覆、正在修改時寫那一件事和取消；不然寫剛做了什麼，有復原的 10 秒後收起來；
    // 這一行蓋在對話最下面，原本在最下面的捲到底，最新的一則不被蓋住
    function Bar(text, undo) {
        clearTimeout(calmTimer);
        now.undo = undo || null;
        calmTimer = undo ? setTimeout(() => Bar(''), 10000) : 0;
        const target = One('[data-msg="' + now.mode.id + '"]', body);
        const line = now.mode.kind === 'reply' && target ? '正在回覆 ' + target.dataset.who : now.mode.kind === 'edit' ? '正在修改這一則' : text;
        One('#msBarText').textContent = line;
        Untip(bar);
        One('#msCalm').hidden = now.mode.kind === '';
        One('#msUndo').hidden = now.mode.kind !== '' || !now.undo;
        const scroll = One('#msScroll', body);
        const end = Boolean(scroll) && scroll.scrollHeight - scroll.scrollTop - scroll.clientHeight < 8;
        bar.hidden = line === '';
        [scroll].filter(() => end).forEach((one) => { one.scrollTop = one.scrollHeight; });
    }

    // 跟站台要、送給站台：帶著內容就是送出；連不上、登入過期被帶去登入頁是 null，並寫連不上
    const ask = (url, sent) => fetch(url, [sent].filter(Boolean).map((one) => ({ method: 'POST', body: one }))[0])
        .then((back) => [back].filter((one) => one.ok && !one.redirected)[0] || null).catch(() => null)
        .then((back) => { [box.dataset.lost].filter(() => !back).forEach((text) => Bar(text)); return back; });

    // 送一件事給站台：防偽欄位加上要送的值；回的是 {kind, message, id}，做不了的原因寫在打字框上面那一行；連不上是 null
    function Post(url, values, more) {
        const sent = more || new FormData(token);
        [new FormData(token)].filter(() => more).forEach((form) => form.forEach((value, name) => sent.append(name, value)));
        Object.entries(values).forEach(([name, value]) => sent.append(name, value));

        return ask(url, sent).then((back) => back && back.json()).then((answer) => {
            [answer].filter((one) => one && one.kind !== 'success').forEach((one) => Bar(one.message));
            return answer && answer.kind === 'success' ? answer : null;
        });
    }

    // 把要到的畫面放進一個容器：同一個容器連著要好幾次，只放最後一次的；焦點原本在裡面的，放回同一個編號的元件上
    function Put(target, url) {
        const turn = (turns.get(target) || 0) + 1;
        turns.set(target, turn);

        return ask(url).then((back) => back && back.text()).then((html) => {
            const got = typeof html === 'string' && turns.get(target) === turn;
            const held = [document.activeElement].filter((one) => one && one.id && target.contains(one)).map((one) => one.id)[0];

            [html].filter(() => got).forEach((one) => {
                Untip(target);
                target.innerHTML = one;
                window.lucide.createIcons();
                [document.getElementById(held)].filter(Boolean).forEach((field) => field.focus());
            });

            return got;
        });
    }

    const Url = (url, values) => url + '?' + new URLSearchParams(values);

    // 換掉一個元素的顯示類別
    function Look(target, classes) {
        target.classList.remove(...looks);
        target.classList.add(...classes.split(' ').filter(Boolean));
    }

    // 收起一塊裡面的提示框：按鈕被換掉、收起來時滑鼠移開不會觸發，提示框會留在原地
    function Untip(root) { All('[data-bs-toggle="tooltip"]', root).forEach((tipped) => [bootstrap.Tooltip.getInstance(tipped)].filter(Boolean).forEach((tip) => tip.dispose())); }

    // 哪幾欄看得到：寬螢幕三欄都在（工具欄收起時兩欄）；窄螢幕只看 pane 那一欄；工具欄裡換成開著的那個工具
    function Lay() {
        const gear = now.gear || now.last;
        Untip(box);
        Look(side, now.pane === 'list' ? 'd-flex' : 'd-none d-md-flex');
        Look(talk, { talk: 'd-flex', list: 'd-none d-md-flex', tool: 'd-none d-lg-flex' }[now.pane]);
        Look(tool, !now.gear ? 'd-none' : now.pane === 'tool' ? 'd-flex' : 'd-none d-lg-flex');

        [One('#msPanelClose', body)].filter(Boolean).forEach((close) => Look(close, !now.gear ? 'd-none' : now.pane === 'tool' ? 'd-inline-flex' : 'd-none d-lg-inline-flex'));
        [One('#msPanelOpen', body)].filter(Boolean).forEach((open) => Look(open, now.gear && now.pane === 'tool' ? 'd-none' : !now.gear ? 'd-inline-flex' : 'd-inline-flex d-lg-none'));

        All('[data-gear]', tool).forEach((one) => one.setAttribute('aria-pressed', String(one.dataset.gear === gear)));
        One('#msLookBox').hidden = gear !== 'file';
        One('#msLockBox').hidden = !(gear === 'key' && now.vault && !now.form);
        One('#msKey').hidden = !(gear === 'key' && !now.vault && now.keyed);
        One('#msSetKey').hidden = !(gear === 'key' && !now.vault && !now.keyed);
        One('#msLogins').hidden = !(gear === 'key' && now.vault && !now.form);
        login.hidden = !(gear === 'key' && now.vault && now.form);
        One('#msFiles').hidden = gear !== 'file';
        One('#msPins').hidden = gear !== 'pin';
    }

    // ── 讀 ──

    const Rooms = () => Put(rows, Url(box.dataset.rooms, { find: One('#msFind').value, kind: now.kind, now: now.room }));
    const Files = () => Put(One('#msFiles'), Url(box.dataset.files, { room: now.room, look: now.look, shelf: now.shelf }));
    const Pins = () => Put(One('#msPins'), Url(box.dataset.pins, { room: now.room }));

    // 對話捲到最新的一則
    const ToEnd = () => [One('#msScroll', body)].filter(Boolean).forEach((scroll) => { scroll.scrollTop = scroll.scrollHeight; });

    // 中間的對話：放好後輸入框空的時候寫傳給誰，收起、展開的按鈕照工具欄；keep 是留在原本捲到的地方
    function Talk(keep) {
        const scroll = One('#msScroll', body);
        const top = scroll ? scroll.scrollTop : 0;
        return Put(body, Url(box.dataset.talk, { room: now.room })).then((got) => {
            [got].filter(Boolean).forEach(() => {
                const who = One('#msWho', body);
                note.placeholder = who.dataset.hint;
                Lay();
                Ready();
                Marks();
                [One('#msScroll', body)].filter(Boolean).forEach((fresh) => { if (keep) { fresh.scrollTop = top; } else { ToEnd(); } });
            });
            return got;
        });
    }

    // 工具欄開著的那個工具重新要
    const Gear = () => ({ file: Files, pin: Pins }[now.gear || now.last] || (() => Promise.resolve()))();

    // 換對話：中間換成那個對話、捲到最新的一則，打字框回到傳新的一則，清單上那一列亮著
    function Open(room) {
        now.room = room;
        now.pane = 'talk';
        now.mode = { kind: '', id: 0 };
        now.picked = [];
        now.look = '';
        now.shelf = '';
        One('#msLook').value = '';
        note.value = '';
        Chips();
        Bar('');
        Lay();
        One('#msFind').value = '';
        return Settle(() => Promise.all([Talk(false), Rooms(), Files(), Pins()]));
    }

    // ── 打字框 ──

    // 送出的按鈕：輸入框是空的、還沒加檔案時不能按；修改時換成打勾，名稱是「儲存」
    function Ready() {
        const who = One('#msWho', body);
        const found = who && who.dataset.found === 'true';
        const closed = Boolean(who) && who.dataset.closed === 'true';
        const edit = now.mode.kind === 'edit';
        const busy = now.sending > 0;
        sendBtn.setAttribute('aria-busy', String(busy));
        note.disabled = closed;
        One('#msAttach').disabled = closed || !found;
        One('#msEmojiOpen').disabled = closed || !found;
        sendBtn.disabled = !found || closed || (note.value.trim() === '' && now.picked.length === 0);
        One('[data-look="send"]', sendBtn).hidden = edit || busy;
        One('[data-look="save"]', sendBtn).hidden = !edit || busy;
        One('[data-look="busy"]', sendBtn).hidden = !busy;
        sendBtn.setAttribute('aria-label', edit ? '儲存' : '送出');
        sendBtn.setAttribute('title', edit ? '儲存' : '送出');
        [bootstrap.Tooltip.getInstance(sendBtn)].filter(Boolean).forEach((tip) => tip.setContent({ '.tooltip-inner': edit ? '儲存' : '送出' }));
    }

    // 輸入框回到傳新的一則
    function Calm() {
        now.mode = { kind: '', id: 0 };
        note.value = '';
        Bar('');
        Marks();
        Ready();
        note.focus();
    }

    // 回覆、修改的那一則亮著
    const Marks = () => All('.ms-msg', body).forEach((one) => one.classList.toggle('ms-on', String(now.mode.id) === one.dataset.msg));

    // 加上去還沒送的檔案：排在字的上面，圖片是縮圖，其他是檔案的圖示
    function Chips() {
        const shelf = One('#msPicked');
        shelf.replaceChildren(...now.picked.map((one) => {
            const chip = One('#msChipFile').content.firstElementChild.cloneNode(true);
            const mini = One('[data-field="mini"]', chip);
            One('[data-field="name"]', chip).textContent = one.file.name;
            One('[data-field="size"]', chip).textContent = one.size;
            [one.url].filter(Boolean).forEach((url) => { mini.replaceChildren(); mini.setAttribute('role', 'img'); mini.setAttribute('aria-label', one.file.name); mini.style.backgroundImage = 'url("' + url + '")'; });
            One('[data-drop]', chip).setAttribute('aria-label', '拿掉' + one.file.name);
            One('[data-drop]', chip).addEventListener('click', () => { now.picked = now.picked.filter((each) => each !== one); [one.url].filter(Boolean).forEach((url) => URL.revokeObjectURL(url)); Chips(); Ready(); note.focus(); });
            return chip;
        }));
        shelf.hidden = now.picked.length === 0;
        window.lucide.createIcons();
    }

    // 檔案的大小：跟訊息、文件工具上的同一種寫法，不到 1 KB 寫 B，不到 1 MB 寫 KB（四捨五入到整數），再大寫 MB（一位小數）
    const Size = (bytes) => (bytes < 1024 ? bytes + ' B' : bytes < 1048576 ? Math.round(bytes / 1024) + ' KB' : (bytes / 1048576).toFixed(1) + ' MB');

    // 加檔案（選的、貼上的、拖進來的）：合計超過 20MB 的那個不加，上面那一行寫出來；圖片先量出原本的寬高，畫的時候照比例
    function Take(one) {
        const photo = one.type.startsWith('image/');
        if (now.picked.reduce((sum, each) => sum + each.file.size, 0) + one.size > Most) { Bar('檔案合計最多 20MB'); return; }
        const measure = photo ? createImageBitmap(one).then((map) => ({ width: map.width, height: map.height }), () => ({ width: 0, height: 0 })) : Promise.resolve({ width: 0, height: 0 });
        measure.then((size) => {
            now.picked = now.picked.concat({ file: one, size: Size(one.size), url: photo && size.width > 0 ? URL.createObjectURL(one) : '', width: size.width, height: size.height });
            Chips();
            Ready();
            note.focus();
        });
    }

    // 送出：修改就換掉那一則的字；不然先傳字（回覆時帶著被回覆的那一則），再一個檔一則照順序傳；
    // 按下去就清空打字框，可以接著打下一則；連著送的照打的順序一則一則送，都送完才重畫一次；傳不出去時字、回覆或修改、檔案放回來
    function Send() {
        const text = note.value.trim();
        const mode = now.mode;
        const files = now.picked;
        const room = now.room;
        if (sendBtn.disabled) { return; }
        Emoji(false);
        note.value = '';
        now.mode = { kind: '', id: 0 };
        now.picked = [];
        Chips();
        Bar('');
        Marks();
        Ready();

        const first = () => mode.kind === 'edit'
            ? Post(box.dataset.edit, { id: mode.id, text })
            : text ? Post(box.dataset.send, { room, text, reply: mode.kind === 'reply' ? mode.id : '' }) : Promise.resolve({ kind: 'success' });

        now.sending += 1;
        Ready();
        queue = queue.then(first).then((done) => {
            if (!done) {
                const said = One('#msBarText').textContent;
                [note.value === '' && now.room === room].filter(Boolean).forEach(() => { note.value = text; now.mode = mode; now.picked = files; Chips(); Marks(); Bar(said); });
                Ready();
                return null;
            }
            return files.reduce((line, one) => line.then((fine) => {
                const sent = new FormData();
                sent.append('file', one.file, one.file.name);
                return Post(box.dataset.attach, { room, width: one.width, height: one.height }, sent).then((back) => fine && Boolean(back));
            }), Promise.resolve(true)).then(() => {
                files.forEach((one) => [one.url].filter(Boolean).forEach((url) => URL.revokeObjectURL(url)));
            });
        }).then(null, () => null).then(() => {
            now.sending -= 1;
            return now.sending === 0 ? Settle(() => Promise.all([Talk(mode.kind === 'edit'), Rooms(), Gear()])) : null;
        }).then(() => {
            Ready();
            [note.disabled].filter((off) => !off).forEach(() => note.focus());
            [now.sending === 0 && again].filter(Boolean).forEach(() => { again = false; Sync(); });
        });
    }

    // ── 一則訊息的動作 ──

    const Msg = (id) => One('[data-msg="' + id + '"]', body);

    // 舊的複製做法：剪貼簿不給寫時（例：沒有給網站剪貼簿的權限），放進一個看不到的框選起來複製
    function Older(text) {
        const area = document.createElement('textarea');
        const held = document.activeElement;
        area.value = text;
        area.readOnly = true;
        area.className = 'position-fixed top-0 start-0 opacity-0';
        document.body.append(area);
        area.select();
        const done = document.execCommand('copy');
        area.remove();
        [held].filter((one) => one && one.focus).forEach((one) => one.focus());
        return done;
    }

    // 複製字，兩種做法都不行時寫出來
    const Copy = (text) => (navigator.clipboard ? navigator.clipboard.writeText(text) : Promise.reject(new Error('no clipboard')))
        .then(() => true, () => Older(text))
        .then((done) => done || (Bar('這個瀏覽器不讓複製，請自己選取複製'), false));

    // 按了複製的那一顆換成打勾 2 秒
    function Tick(button) {
        One('[data-look="icon"]', button).hidden = true;
        One('[data-look="done"]', button).hidden = false;
        setTimeout(() => { One('[data-look="icon"]', button).hidden = false; One('[data-look="done"]', button).hidden = true; }, 2000);
    }

    // 「⋯」和右上角那一排的每一件事
    const acts = {
        reply: (row) => { now.mode = { kind: 'reply', id: Number(row.dataset.msg) }; note.value = ''; Bar(''); Marks(); Ready(); note.focus(); },
        edit: (row) => { now.mode = { kind: 'edit', id: Number(row.dataset.msg) }; note.value = row.dataset.text; Bar(''); Marks(); Ready(); note.focus(); note.setSelectionRange(note.value.length, note.value.length); },
        copy: (row) => Copy(row.dataset.text).then((done) => { [done].filter(Boolean).forEach(() => Bar('已複製')); }),
        pin: (row) => Post(box.dataset.pin, { id: row.dataset.msg }).then((done) => done && Settle(() => Promise.all([Talk(true), Pins()]))),
        unpin: (row) => Post(box.dataset.unpin, { id: row.dataset.msg }).then((done) => done && Settle(() => Promise.all([Talk(true), Pins()]))),
        forward: (row) => { now.moving = Number(row.dataset.msg); One('#msTo').value = ''; Targets(); bootstrap.Modal.getOrCreateInstance(pick).show(); },
        delete: (row) => Post(box.dataset.delete, { id: row.dataset.msg }).then((done) => {
            if (!done) { return null; }
            [now.mode.id === Number(row.dataset.msg)].filter(Boolean).forEach(() => { now.mode = { kind: '', id: 0 }; note.value = ''; Ready(); });
            const back = () => Post(box.dataset.restore, { id: done.id }).then((fine) => fine && Settle(() => Promise.all([Talk(true), Rooms(), Gear()])).then(() => Bar('')));
            return Settle(() => Promise.all([Talk(true), Rooms(), Gear()])).then(() => Bar('已刪除一則訊息', back));
        }),
        'copy-user': (row, button) => Secret(row).then((got) => got && Copy(got.user).then((done) => { [done].filter(Boolean).forEach(() => Tick(button)); })),
        'copy-pass': (row, button) => Secret(row).then((got) => got && Copy(got.secret).then((done) => { [done].filter(Boolean).forEach(() => Tick(button)); })),
    };

    // 傳來的帳密：按了才跟站台要
    const Secret = (row) => ask(Url(box.dataset.secret, { id: row.dataset.msg })).then((back) => back && back.json()).then((got) => (got && got.found ? got : null));

    // 捲到某一則，那一則亮著；窄螢幕回到對話
    function Jump(id) {
        now.pane = 'talk';
        now.gear = wide() ? now.gear : '';
        Lay();
        const row = Msg(id);
        All('.ms-msg', body).forEach((one) => one.classList.toggle('ms-on', one === row));
        [row].filter(Boolean).forEach((one) => one.scrollIntoView({ block: 'center' }));
    }

    // ── 轉發、新訊息的對話框 ──

    const Targets = () => Put(One('#msToRows'), Url(box.dataset.targets, { find: One('#msTo').value }));
    const People = () => Put(One('#msWhomRows'), Url(box.dataset.targets, { find: One('#msWhom').value, people: '1', chosen: now.chosen.map((one) => one.peer).join(' ') }));

    // 新訊息：勾了的人排在搜尋框裡的最前面；成員上限跟著勾的人數；勾兩個人以上多出群組名稱，按鈕換成建立群組訊息
    function Chosen() {
        const whom = One('#msWhom');
        All('[data-chip]', One('#msWhomBox')).forEach((one) => one.remove());
        now.chosen.forEach((one) => {
            const chip = One('#msChip').content.firstElementChild.cloneNode(true);
            chip.dataset.chip = one.peer;
            One('[data-field="name"]', chip).textContent = one.name;
            One('[data-drop]', chip).setAttribute('aria-label', '拿掉' + one.name);
            One('[data-drop]', chip).setAttribute('title', '拿掉' + one.name);
            One('[data-drop]', chip).addEventListener('click', () => { now.chosen = now.chosen.filter((each) => each !== one); Chosen(); People(); whom.focus(); });
            whom.before(chip);
        });
        window.lucide.createIcons();
        One('#msNewCount').textContent = '成員上限：' + (now.chosen.length + 1) + '/10';
        One('#msGroup').hidden = now.chosen.length < 2;
        One('#msGroupName').placeholder = now.chosen.map((one) => one.name).join('、');
        One('#msNewGo').disabled = now.chosen.length === 0;
        One('#msNewGoText').textContent = now.chosen.length < 2 ? '建立訊息' : '建立群組訊息';
    }

    // ── 保險箱 ──

    const Bytes = (text) => Uint8Array.from(atob(text), (char) => char.charCodeAt(0));
    const Text64 = (bytes) => btoa(String.fromCharCode(...new Uint8Array(bytes)));
    const Random = () => crypto.getRandomValues(new Uint8Array(16));

    // 用鑰匙推出金鑰：PBKDF2-SHA256，鹽和回合數存在站台；推出來的金鑰只留在這一頁，鎖上、離開就不見
    const Derive = (typed, salt, rounds) => crypto.subtle.importKey('raw', new TextEncoder().encode(typed), 'PBKDF2', false, ['deriveKey'])
        .then((base) => crypto.subtle.deriveKey({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations: rounds }, base, { name: 'AES-CBC', length: 256 }, false, ['encrypt', 'decrypt']));

    // 解開一段亂碼、鎖住一段字：解出來不是完整的字就算解不開；鎖住時每次產生新的初始向量，交回 base64 的 {iv, cipher}
    const Unseal = (key, iv, cipher) => crypto.subtle.decrypt({ name: 'AES-CBC', iv: Bytes(iv) }, key, Bytes(cipher)).then((plain) => new TextDecoder('utf-8', { fatal: true }).decode(plain));
    function Seal(key, text) {
        const iv = Random();
        return crypto.subtle.encrypt({ name: 'AES-CBC', iv }, key, new TextEncoder().encode(text)).then((cipher) => ({ iv: Text64(iv), cipher: Text64(cipher) }));
    }

    // 一行說明：平常寫 data-hint，錯了換成錯誤、前面加警示圖示、輸入框標紅
    function Say(says, fields, text) {
        One('[data-says]', says).textContent = text || says.dataset.hint;
        One('[data-look="warn"]', says).hidden = !text;
        says.classList.toggle('sp-warn', Boolean(text));
        fields.forEach((field) => field.classList.toggle('is-invalid', Boolean(text)));
    }

    // 按鈕送出中：留在原處，圖示換成轉圈，不變灰
    function Busy(button, on) {
        button.disabled = on;
        button.setAttribute('aria-busy', String(on));
        One('[data-look="icon"]', button).hidden = on;
        One('[data-look="busy"]', button).hidden = !on;
    }

    // 跟站台要保險箱，用金鑰把每一組解開：{id, name, url, username, password, note}
    const OpenItems = (key, vault) => Promise.all(vault.items.map((item) => Unseal(key, item.iv, item.cipher).then((json) => Object.assign({ name: '', url: '', username: '', password: '', note: '' }, JSON.parse(json), { id: item.id }))));
    const Reload = () => ask(box.dataset.vault).then((back) => back && back.json()).then((vault) => vault && now.key && OpenItems(now.key, vault).then((items) => { now.vault = items; Logins(); Lay(); }));

    // 輸入鑰匙打開保險箱：驗證字解得開、解出來有字，每一組也都解得開就是對的（員工編號換過也打得開）；解的時候按鈕轉圈；錯了那一行換成錯誤、游標回到輸入框
    function Unlock() {
        const field = One('#msKeyIn');
        const says = One('#msKeySays');
        const typed = field.value;
        const wrong = (text) => { Say(says, [field], text); field.value = ''; field.focus(); };
        Busy(One('#msUnlock'), true);

        ask(box.dataset.vault).then((back) => back && back.json()).then((vault) => {
            if (!vault) { return null; }
            if (!vault.key) { wrong('還沒有保險箱'); return null; }
            return Derive(typed, Bytes(vault.key.salt), vault.key.iterations)
                .then((key) => Unseal(key, vault.key.iv, vault.key.cipher).then((owner) => {
                    if (owner === '') { throw new Error('wrong key'); }
                    return OpenItems(key, vault).then((items) => ({ key, items }));
                }))
                .then((open) => {
                    now.key = open.key;
                    now.vault = open.items;
                    field.value = '';
                    Say(says, [field], '');
                    Logins();
                    Lay();
                }, () => wrong('鑰匙不對，再試一次'));
        }).then(() => { Busy(One('#msUnlock'), false); });
    }

    // 設定鑰匙的兩格：不到 8 個字、兩次不一樣時寫出來；回的是錯在哪（空字串是對的）
    function KeyWrong() {
        const typed = One('#msSetKeyIn').value;
        return typed.length < 8 ? '鑰匙至少 8 個字' : typed !== One('#msSetKeyTwice').value ? '兩次輸入的鑰匙不一樣' : '';
    }

    // 建保險箱：鑰匙推出金鑰，鎖住自己的 AD 當驗證字送出去；鑰匙不送出去。建好就是打開的
    function CreateVault() {
        const fields = [One('#msSetKeyIn'), One('#msSetKeyTwice')];
        const says = One('#msSetKeySays');
        const button = One('#msSetKeyGo');
        const wrong = KeyWrong();
        Say(says, fields, wrong);
        if (wrong) { (wrong === '鑰匙至少 8 個字' ? fields[0] : fields[1]).focus(); return; }

        const salt = Random();
        Busy(button, true);
        ask(box.dataset.vault).then((back) => back && back.json()).then((vault) => vault && Derive(fields[0].value, salt, vault.rounds).then((key) => Seal(key, vault.owner).then((sealed) =>
            Post(box.dataset.vaultCreate, { salt: Text64(salt), iv: sealed.iv, cipher: sealed.cipher }).then((done) => {
                if (!done) { Say(says, [], One('#msBarText').textContent); Bar(''); return; }
                now.key = key;
                now.vault = [];
                now.keyed = true;
                fields.forEach((field) => { field.value = ''; });
                Say(says, fields, '');
                Logins();
                Lay();
            })))).then(() => Busy(button, false));
    }

    // 新增、編輯帳密：工具欄換成表單，編輯時填好那一組，游標在名稱
    function Edit(one) {
        now.editing = one ? one.id : 0;
        now.form = true;
        One('#msLoginName').textContent = one ? '編輯帳密' : '新增帳密';
        One('#msLoginTitle').value = one ? one.name : '';
        One('#msLoginUrl').value = one ? one.url : '';
        One('#msLoginUser').value = one ? one.username : '';
        One('#msLoginPass').value = one ? one.password : '';
        One('#msLoginDrop').disabled = !one;
        Show(false);
        Say(One('#msLoginTitleSays'), [One('#msLoginTitle')], '');
        Lay();
        One('#msToolBody').scrollTop = 0;
        One('#msLoginTitle').focus();
    }

    // 回帳密：工具欄換回帳密；用鍵盤的，焦點回到新增的按鈕（用滑鼠、手指的不移，提示框才不會自己跳出來）
    function Back() {
        const held = login.contains(document.activeElement);
        now.form = false;
        Lay();
        [One('#msLoginAdd')].filter((one) => held && hand === 'key' && !one.closest('[hidden]')).forEach((one) => one.focus());
    }

    // 顯示、藏起密碼
    function Show(on) {
        const button = One('#msLoginShow');
        One('#msLoginPass').type = on ? 'text' : 'password';
        button.setAttribute('aria-pressed', String(on));
        button.setAttribute('aria-label', on ? '藏起密碼' : '顯示密碼');
        button.setAttribute('title', on ? '藏起密碼' : '顯示密碼');
        One('[data-look="show"]', button).hidden = on;
        One('[data-look="hide"]', button).hidden = !on;
    }

    // 儲存一組：名稱要填；在這台瀏覽器鎖好才送出去，新增是一組新的、編輯換掉那一組的內容
    function SaveLogin() {
        const title = One('#msLoginTitle');
        const says = One('#msLoginTitleSays');
        const button = One('#msLoginSave');
        const old = (now.vault || []).find((one) => one.id === now.editing);
        if (title.value.trim() === '') { Say(says, [title], '要填名稱'); title.focus(); return; }

        const item = { name: title.value.trim(), url: One('#msLoginUrl').value.trim(), username: One('#msLoginUser').value, password: One('#msLoginPass').value, note: old ? old.note : '' };
        Busy(button, true);
        Seal(now.key, JSON.stringify(item)).then((sealed) => Post(box.dataset.vaultSave, { id: now.editing || '', iv: sealed.iv, cipher: sealed.cipher }).then((done) => {
            if (!done) { Say(says, [], One('#msBarText').textContent); Bar(''); return null; }
            return Reload().then(() => Back());
        })).then(() => Busy(button, false));
    }

    // 刪除正在編輯的那一組（表單最下面左邊的「刪除」）：直接刪、回到帳密，帳密那一欄最上面寫刪了哪一組和復原，10 秒內可以復原；刪不了的原因寫在名稱下面那一行
    function DropLogin() {
        const one = (now.vault || []).find((each) => each.id === now.editing);
        const button = One('#msLoginDrop');
        if (!one) { return; }
        Busy(button, true);
        Post(box.dataset.vaultRemove, { id: one.id }).then((done) => {
            if (!done) { Say(One('#msLoginTitleSays'), [], One('#msBarText').textContent); Bar(''); return null; }
            Gone({ id: done.id, name: one.name });
            return Reload().then(() => Back());
        }).then(() => Busy(button, false));
    }

    // 帳密那一欄最上面那一行：剛刪了哪一組和復原，10 秒後收起來
    function Gone(gone) {
        clearTimeout(goneTimer);
        now.gone = gone;
        goneTimer = gone ? setTimeout(() => Gone(null), 10000) : 0;
        Untip(One('#msLoginBar'));
        One('#msLoginBarText').textContent = gone ? '已刪除「' + gone.name + '」' : '';
        One('#msLoginBar').hidden = !gone;
    }

    // 保險箱的每一組：一組一列，名稱（點了編輯）、帳號，右邊登入、複製帳號、複製密碼、傳到這個對話；沒有時寫還沒有帳密
    function Logins() {
        One('#msLoginEmpty').hidden = !(now.vault && now.vault.length === 0);
        Untip(One('#msLoginRows'));
        One('#msLoginRows').replaceChildren(...(now.vault || []).map((one) => {
            const row = One('#msLoginRow').content.firstElementChild.cloneNode(true);
            One('[data-field="name"]', row).textContent = one.name || '';
            One('[data-field="user"]', row).textContent = one.username || '';
            All('[data-login]', row).forEach((button) => {
                const icon = button.innerHTML;
                const tick = () => { button.innerHTML = '<i data-lucide="check" aria-hidden="true"></i>'; window.lucide.createIcons(); setTimeout(() => { button.innerHTML = icon; window.lucide.createIcons(); }, 2000); };
                const run = {
                    edit: () => Edit(one),
                    open: () => { [one.url].filter(Boolean).forEach((url) => window.open(/^https?:\/\//i.test(url) ? url : 'https://' + url, '_blank', 'noopener')); Copy(one.username || '').then((done) => done && tick()); },
                    user: () => Copy(one.username || '').then((done) => done && tick()),
                    pass: () => Copy(one.password || '').then((done) => done && tick()),
                    send: () => Post(box.dataset.card, { room: now.room, name: one.name || '', user: one.username || '', pass: one.password || '' })
                        .then((done) => { if (!done) { return null; } now.pane = 'talk'; now.gear = wide() ? now.gear : ''; Lay(); return Settle(() => Promise.all([Talk(false), Rooms(), Gear()])); }),
                }[button.dataset.login];
                button.addEventListener('click', run);
            });
            return row;
        }));
        window.lucide.createIcons();
    }

    // ── 別人做的事 ──

    // 每個對話的版本：{room: mark}
    const Versions = () => ask(box.dataset.marks).then((back) => back && back.json()).then((list) => list && Object.fromEntries(list.map((one) => [one.room, one.mark])));

    // 自己做完一件事：先記下現在的版本再重畫，推來同一件事時不再重畫；重畫時又有人改了，版本對不上，推來時照常重畫
    const Settle = (redraw) => Versions().then((marks) => redraw().then((back) => { [marks].filter(Boolean).forEach((one) => { now.seen = one; synced = Date.now(); }); return back; }));

    // 跟站台比每個對話的版本：有變的才重畫清單（順序跟著變）；正在看的對話變了才重畫它和工具欄，原本在最下面的捲到最新的一則，不然留在原處；
    // 對話裡的選單開著時等它關了再畫；同時只比一次，比的時候又來一次就比完再比
    function Sync() {
        if (syncing) { again = true; return syncing; }
        if (now.sending > 0) { again = true; return Promise.resolve(); }
        if (One('.dropdown-menu.show', body)) { again = true; return Promise.resolve(); }
        syncing = Versions().then((marks) => {
            if (!marks) { return null; }
            const seen = now.seen || marks;
            const changed = Object.keys(marks).filter((room) => seen[room] !== marks[room]).concat(Object.keys(seen).filter((room) => !(room in marks)));
            now.seen = marks;
            synced = Date.now();
            if (changed.length === 0) { return null; }
            const scroll = One('#msScroll', body);
            const end = !scroll || scroll.scrollHeight - scroll.scrollTop - scroll.clientHeight < 8;
            return Promise.all([Rooms(), ...(changed.includes(now.room) ? [Talk(!end), Gear()] : [])]);
        }).then(() => {
            syncing = null;
            [again].filter(Boolean).forEach(() => { again = false; Sync(); });
        });
        return syncing;
    }

    // 聽站台推來的：接上（含斷線後接回）時整個比一次，推來一個對話變了也比；斷了瀏覽器自己接回
    function Listen() {
        stream = new EventSource(box.dataset.stream);
        stream.addEventListener('open', Sync);
        stream.addEventListener('message', Sync);
    }

    // ── 表情 ──

    // 表情放到它的按鈕旁邊：靠按鈕的左邊對齊、開在下面；下面放不下、上面比較寬就開在上面；再推回畫面裡，四邊留 8px
    function Emoji(open) {
        const button = One('#msEmojiOpen');
        emoji.classList.toggle('show', open);
        button.setAttribute('aria-expanded', String(open));
        if (!open) { return; }
        const at = button.getBoundingClientRect();
        const edge = 8;
        const gap = 2;
        const tall = window.innerHeight;
        const below = tall - edge - at.bottom - gap;
        const above = at.top - gap - edge;
        const up = emoji.offsetHeight > below && above > below;
        emoji.style.top = Math.round(Math.max(edge, Math.min(up ? at.top - gap - emoji.offsetHeight : at.bottom + gap, tall - edge - emoji.offsetHeight))) + 'px';
        emoji.style.left = Math.round(Math.max(edge, Math.min(at.left, document.documentElement.clientWidth - edge - emoji.offsetWidth))) + 'px';
        [One('[data-emoji]', emoji)].filter(Boolean).forEach((first) => first.focus());
    }

    // ── 接上每一個按鈕 ──

    // 清單：邊打邊找（停一下才要）、點一個對話打開
    One('#msFind').addEventListener('input', () => { clearTimeout(findTimer); findTimer = setTimeout(Rooms, 250); });
    rows.addEventListener('click', (event) => [event.target.closest('[data-room]')].filter(Boolean).forEach((one) => Open(one.dataset.room)));

    // 「工具」選單：選的那一項打勾，第二列的小字跟著，選的不是全部時那一顆亮著
    All('[data-kind]', side).forEach((item) => item.addEventListener('click', () => {
        now.kind = item.dataset.kind;
        All('[data-kind]', side).forEach((one) => { one.classList.toggle('active', one === item); one.setAttribute('aria-checked', String(one === item)); });
        One('#msListName').textContent = One('span:last-child', item).textContent + '對話';
        One('#msTools').dataset.on = String(now.kind !== 'all');
        Rooms();
    }));

    // 新訊息：開對話框，什麼都還沒勾
    One('#msNewOpen').addEventListener('click', () => {
        now.chosen = [];
        One('#msWhom').value = '';
        One('#msGroupName').value = '';
        Chosen();
        People();
        bootstrap.Modal.getOrCreateInstance(fresh).show();
    });
    // 對話框打開時收起畫面上的提示框：遮罩蓋住按鈕後滑鼠移開不會觸發，提示框會留在對話框上面
    [fresh, pick].forEach((one) => one.addEventListener('show.bs.modal', () => Untip(document)));
    fresh.addEventListener('shown.bs.modal', () => One('#msWhom').focus());
    One('#msWhom').addEventListener('input', () => { clearTimeout(whomTimer); whomTimer = setTimeout(People, 250); });
    One('#msWhomRows').addEventListener('change', (event) => [event.target.closest('[data-peer]')].filter(Boolean).forEach((one) => {
        now.chosen = one.checked ? now.chosen.concat({ peer: one.dataset.peer, name: one.dataset.name }) : now.chosen.filter((each) => each.peer !== one.dataset.peer);
        Chosen();
        People();
    }));
    One('#msNewForm').addEventListener('submit', (event) => {
        event.preventDefault();
        if (now.chosen.length === 0) { return; }
        const form = event.target;
        window.Sending(form, true, event.submitter);
        Post(box.dataset.group, { members: now.chosen.map((one) => one.peer).join(' '), name: One('#msGroupName').value }).then((done) => {
            if (!done) { One('#msWhomHelp').textContent = One('#msBarText').textContent; One('#msWhomHelp').className = 'sp-warn'; Bar(''); return; }
            One('#msWhomHelp').textContent = '把同事加進對話';
            One('#msWhomHelp').className = 'sp-cap';
            bootstrap.Modal.getOrCreateInstance(fresh).hide();
            const group = done.id.startsWith('g');
            [now.kind === 'one' && group, now.kind === 'group' && !group].filter(Boolean).forEach(() => One('[data-kind="all"]', side).click());
            Open(done.id);
        }).finally(() => window.Sending(form, false));
    });

    // 轉發：搜尋名字、點一個對話就傳過去
    pick.addEventListener('shown.bs.modal', () => One('#msTo').focus());
    One('#msTo').addEventListener('input', () => { clearTimeout(toTimer); toTimer = setTimeout(Targets, 250); });
    One('#msToRows').addEventListener('click', (event) => [event.target.closest('[data-room]')].filter(Boolean).forEach((one) => {
        Post(box.dataset.forward, { id: now.moving, room: one.dataset.room }).then((done) => {
            bootstrap.Modal.getOrCreateInstance(pick).hide();
            if (!done) { return; }
            Settle(() => Promise.all([one.dataset.room === now.room ? Talk(false) : Promise.resolve(), Rooms(), Gear()])).then(() => Bar(done.message));
        });
    }));

    // 中間：名字那一列的回清單、收起或展開工具欄；一則訊息的動作；點一則，那一則右上角的一排出現，再點一下收起來
    body.addEventListener('click', (event) => {
        const act = event.target.closest('[data-act]');
        const row = event.target.closest('.ms-msg');
        if (event.target.closest('#msBack')) { now.pane = 'list'; Lay(); return; }
        if (event.target.closest('#msPanelClose')) { now.gear = ''; now.pane = 'talk'; Lay(); return; }
        if (event.target.closest('#msPanelOpen')) { now.gear = now.last; now.pane = 'tool'; Lay(); Gear(); return; }
        if (act && row) { [bootstrap.Tooltip.getInstance(act)].filter(Boolean).forEach((tip) => tip.dispose()); acts[act.dataset.act](row, act); return; }
        if (row && !event.target.closest('a, button')) {
            All('.ms-msg.ms-on', body).filter((one) => one !== row).forEach((one) => one.classList.remove('ms-on'));
            row.classList.toggle('ms-on');
            // 觸控時那一排出現在那一則的下面：最後一則的那一排捲進看得到的地方
            [One('.ms-acts', row)].filter(() => row.classList.contains('ms-on')).forEach((acts) => acts.scrollIntoView({ block: 'nearest' }));
        }
    });
    document.addEventListener('click', (event) => {
        [event.target.closest('.ms-msg, [data-jump]')].filter((one) => !one).forEach(() => All('.ms-msg.ms-on', body).filter((one) => String(now.mode.id) !== one.dataset.msg).forEach((one) => one.classList.remove('ms-on')));
        [emoji.classList.contains('show') && !event.target.closest('#msEmoji, #msEmojiOpen')].filter(Boolean).forEach(() => Emoji(false));
    });

    // 打字框：Enter 送出、Shift+Enter 換行，觸控的 Enter 是換行；打字、貼上檔案、拖進來的檔案；附上檔案；表情
    note.enterKeyHint = touch() ? 'enter' : 'send';
    note.addEventListener('input', Ready);
    note.addEventListener('keydown', (event) => {
        if (event.key !== 'Enter' || event.shiftKey || event.isComposing || touch()) { return; }
        event.preventDefault();
        Send();
    });
    note.addEventListener('paste', (event) => {
        const files = [...event.clipboardData.files];
        if (files.length === 0 || event.clipboardData.getData('text/plain') !== '') { return; }
        event.preventDefault();
        files.forEach(Take);
    });
    One('#msSend').addEventListener('submit', (event) => { event.preventDefault(); Send(); });
    const write = One('.ms-write');
    const ready = () => Boolean(One('#msWho', body)) && !note.disabled && One('#msWho', body).dataset.found === 'true';
    ['dragenter', 'dragover'].forEach((name) => write.addEventListener(name, (event) => {
        if (!event.dataTransfer.types.includes('Files') || !ready()) { return; }
        event.preventDefault();
        event.dataTransfer.dropEffect = 'copy';
        write.classList.add('ms-drop');
    }));
    write.addEventListener('dragleave', (event) => [event.relatedTarget].filter((one) => !one || !write.contains(one)).forEach(() => write.classList.remove('ms-drop')));
    write.addEventListener('drop', (event) => {
        write.classList.remove('ms-drop');
        if (!event.dataTransfer.types.includes('Files') || !ready()) { return; }
        event.preventDefault();
        [...event.dataTransfer.files].forEach(Take);
    });
    One('#msCalm').addEventListener('click', Calm);
    One('#msUndo').addEventListener('click', () => [now.undo].filter(Boolean).forEach((undo) => { now.undo = null; undo(); }));
    One('#msAttach').addEventListener('click', () => file.click());
    file.addEventListener('change', () => { const files = [...file.files]; file.value = ''; files.forEach(Take); });
    One('#msEmojiOpen').addEventListener('click', () => Emoji(!emoji.classList.contains('show')));
    emoji.addEventListener('click', (event) => [event.target.closest('[data-emoji]')].filter(Boolean).forEach((one) => {
        const char = one.dataset.emoji;
        const from = note.selectionStart;
        const to = note.selectionEnd;
        note.value = note.value.slice(0, from) + char + note.value.slice(to);
        note.focus();
        note.setSelectionRange(from + char.length, from + char.length);
        Ready();
    }));
    [emoji, One('#msEmojiOpen')].forEach((one) => one.addEventListener('keydown', (event) => {
        if (event.key !== 'Escape' || !emoji.classList.contains('show')) { return; }
        Emoji(false);
        One('#msEmojiOpen').focus();
    }));
    window.addEventListener('resize', () => Emoji(false));
    One('#main').addEventListener('scroll', () => Emoji(false));

    // 工具欄：按最上面的一個工具，底下換成它；窄螢幕的回對話；鎖上；鑰匙；文件的搜尋、點開一段；點一個捲到那一則；取消釘選
    tool.addEventListener('click', (event) => {
        const gear = event.target.closest('[data-gear]');
        const jump = event.target.closest('[data-jump]');
        const shelf = event.target.closest('[data-shelf]');
        const unpin = event.target.closest('button[data-unpin]'); // 只找按鈕：外框 #msBox 也有 data-unpin（取消釘選的網址）
        if (gear) { now.gear = gear.dataset.gear; now.last = gear.dataset.gear; now.pane = 'tool'; Lay(); Gear(); return; }
        if (event.target.closest('#msToolBack')) { now.gear = ''; now.pane = 'talk'; Lay(); return; }
        if (event.target.closest('#msLock')) { now.vault = null; now.key = null; now.form = false; Gone(null); Logins(); Lay(); return; }
        if (event.target.closest('[data-login-back]')) { Back(); return; }
        if (event.target.closest('#msLoginAdd, #msLoginFirst')) { Edit(null); return; }
        if (event.target.closest('#msLoginUndo')) { [now.gone].filter(Boolean).forEach((gone) => { Gone(null); Post(box.dataset.vaultRestore, { id: gone.id }).then((done) => done && Reload()); }); return; }
        if (jump) { Jump(jump.dataset.jump); return; }
        if (shelf) { now.shelf = shelf.dataset.shelf; Files(); return; }
        if (unpin) { Post(box.dataset.unpin, { id: unpin.dataset.unpin }).then((done) => done && Promise.all([Talk(true), Pins()])); }
    });
    One('#msKey').addEventListener('submit', (event) => { event.preventDefault(); Unlock(); });
    One('#msKeyIn').addEventListener('input', () => [One('#msKeySays')].filter((says) => says.classList.contains('sp-warn')).forEach((says) => Say(says, [One('#msKeyIn')], '')));

    // 設定鑰匙：按建立時檢查；錯過一次之後邊打邊檢查，改對了錯誤馬上拿掉
    One('#msSetKey').addEventListener('submit', (event) => { event.preventDefault(); CreateVault(); });
    ['#msSetKeyIn', '#msSetKeyTwice'].forEach((name) => One(name).addEventListener('input', () => [One('#msSetKeySays')]
        .filter((says) => says.classList.contains('sp-warn')).forEach((says) => Say(says, [One('#msSetKeyIn'), One('#msSetKeyTwice')], KeyWrong()))));

    // 新增、編輯帳密的表單：名稱錯過一次之後邊打邊檢查；顯示密碼；Esc 回帳密；刪除；儲存。記下最後一下是鍵盤還是滑鼠、手指，回帳密時決定焦點要不要移
    document.addEventListener('keydown', () => { hand = 'key'; }, true);
    document.addEventListener('pointerdown', () => { hand = 'pointer'; }, true);
    login.addEventListener('keydown', (event) => [event.key === 'Escape'].filter(Boolean).forEach(() => { event.preventDefault(); Back(); }));
    One('#msLoginTitle').addEventListener('input', () => [One('#msLoginTitleSays')].filter((says) => says.classList.contains('sp-warn'))
        .forEach((says) => Say(says, [One('#msLoginTitle')], One('#msLoginTitle').value.trim() === '' ? '要填名稱' : '')));
    One('#msLoginShow').addEventListener('click', () => Show(One('#msLoginPass').type === 'password'));
    One('#msLoginDrop').addEventListener('click', DropLogin);
    One('#FormDataLogin').addEventListener('submit', (event) => { event.preventDefault(); SaveLogin(); });
    One('#msLook').addEventListener('input', () => { clearTimeout(lookTimer); lookTimer = setTimeout(() => { now.look = One('#msLook').value; Files(); }, 250); });

    // 別人做的事：對話裡的選單關了補畫等著的；回到這一頁時比一次；沒接上時每 10 秒、接著時每 60 秒也比一次，斷掉沒再接的重接
    body.addEventListener('hidden.bs.dropdown', () => [again].filter(Boolean).forEach(() => { again = false; Sync(); }));
    document.addEventListener('visibilitychange', () => [document.visibilityState === 'visible'].filter(Boolean).forEach(() => Sync()));
    setInterval(() => {
        const open = stream && stream.readyState === EventSource.OPEN;
        [stream && stream.readyState === EventSource.CLOSED].filter(Boolean).forEach(() => { stream.close(); Listen(); });
        [!open || Date.now() - synced >= 60000].filter(Boolean).forEach(() => Sync());
    }, 10000);

    // 一打開：寬螢幕中間是跟自己的對話，右邊工具欄展開著；窄螢幕是清單。頁面只有空的容器，清單、對話、文件、釘選跟站台要同一支部分視圖畫，
    // 對話的名字、打字框空的時候寫的字跟著對話一起來；畫好再接上即時更新
    Lay();
    Chips();
    Ready();
    Logins();
    Settle(() => Promise.all([Talk(false), Rooms(), Files(), Pins()])).then(Listen);
})();
