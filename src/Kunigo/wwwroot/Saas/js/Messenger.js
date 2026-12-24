'use strict';

// 通訊頁：讓人員在一頁裡傳訊息、看對話、用工具欄和保險箱
(function () {
    // 找一個：拿畫面上符合的第一個元素
    const One = (selector, root) => (root || document).querySelector(selector);
    // 找每一個：拿畫面上符合的每一個元素
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const box = One('#msBox');
    const side = One('#msSide');
    const talk = One('#msTalk');
    const tool = One('#msTool');
    const rows = One('#msRows');
    const body = One('#msTalkBody');
    const note = One('#msNote');
    note.Draw();
    const bar = One('#msBar');
    const token = One('#msDo');
    const emoji = One('#msEmoji');
    const pick = One('#msPick');
    const fresh = One('#msNew');
    const login = One('#FormDataLogin');
    const Step = 100;
    const turns = new WeakMap();
    // 寬螢幕：畫面寬到三欄都放得下
    const wide = () => window.matchMedia('(min-width: 992px)').matches;
    const looks = ['d-flex', 'd-none', 'd-md-flex', 'd-lg-flex', 'd-inline-flex', 'd-lg-inline-flex', 'd-lg-none'];

    const now = { room: box.dataset.me, kind: 'all', pane: 'list', gear: 'key', last: 'key', mode: { kind: '', id: 0 }, look: '', shelf: '', vault: null, key: null,
        keyed: box.dataset.keyed === 'true', form: false, editing: 0, gone: null, chosen: [], moving: 0, undo: null, said: '', sending: 0, seen: null, count: Step };
    let goneTimer = 0;
    let syncing = null;
    let older = false;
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
    const unsent = new Map();

    // 打字框上面那一行：讓人員看到正在回覆、修改哪一則，或剛做了什麼和復原
    function Bar(text, undo) {
        clearTimeout(calmTimer);
        now.undo = undo || null;
        calmTimer = undo ? setTimeout(() => Bar(''), Number(document.body.dataset.undo) * 1000) : 0;
        now.said = text;
        const target = One('[data-msg="' + now.mode.id + '"]', body);
        const doing = now.mode.kind === 'reply' && target ? '正在回覆 ' + target.dataset.who : now.mode.kind === 'edit' ? '正在修改這一則' : '';
        const line = doing && undo ? doing : [doing, text].filter(Boolean).join('；');
        One('#msBarText').textContent = line;
        Untip(bar);
        One('#msCalm').hidden = now.mode.kind === '';
        One('#msUndo').hidden = now.mode.kind !== '' || !now.undo;
        const scroll = One('#msScroll', body);
        const end = Boolean(scroll) && scroll.scrollHeight - scroll.scrollTop - scroll.clientHeight < 8;
        bar.hidden = line === '';
        if (end) { scroll.scrollTop = scroll.scrollHeight; }
    }

    // 跟站台要資料：拿畫面、送出內容，連不上時寫出來
    const ask = (url, sent) => window.Ask(url, sent ? { method: 'POST', body: sent } : {})
        .then((back) => { if (!back) { Bar(window.Lost()); } return back; });

    // 送出一件事：讓站台做一件事，做不了的原因寫在打字框上面那一行
    function Post(url, values) {
        const sent = new FormData(token);
        Pairs(values).forEach(([name, value]) => sent.append(name, value));

        return ask(url, sent).then((back) => back && back.json()).then((answer) => {
            if (!answer) { return null; }
            if (answer.kind !== 'success') { Bar(answer.message); return null; }
            return answer;
        });
    }

    // 換一塊畫面：把站台畫好的部分視圖放進容器，焦點留在原本的元件上
    function Put(target, url) {
        const turn = (turns.get(target) || 0) + 1;
        turns.set(target, turn);

        return ask(url).then((back) => back && back.text()).then((html) => {
            if (html === null || turns.get(target) !== turn) { return false; }
            const held = target.contains(document.activeElement) && document.activeElement.id;
            Untip(target);
            target.innerHTML = html;
            window.lucide.createIcons();
            if (held) { document.getElementById(held)?.focus(); }
            return true;
        });
    }

    // 一個值一對：一格有好幾個值時每一個各送一次
    const Pairs = (values) => Object.entries(values).flatMap(([name, value]) => [value].flat().map((one) => [name, one]));
    // 網址：把查詢的值接到網址後面
    const Url = (url, values) => url + '?' + new URLSearchParams(Pairs(values));

    // 顯示類別：換掉一個元素是顯示還是收起
    function Look(target, classes) {
        target.classList.remove(...looks);
        target.classList.add(...classes.split(' ').filter(Boolean));
    }

    // 收起提示框：按鈕換掉、收起時不讓提示框留在原地
    function Untip(root) { All('[data-bs-toggle="tooltip"]', root).forEach((tipped) => bootstrap.Tooltip.getInstance(tipped)?.dispose()); }

    // 版面：讓人員在寬、窄螢幕看到該看的那幾欄和開著的工具
    function Lay() {
        const gear = now.gear || now.last;
        Untip(box);
        Look(side, now.pane === 'list' ? 'd-flex' : 'd-none d-md-flex');
        Look(talk, { talk: 'd-flex', list: 'd-none d-md-flex', tool: 'd-none d-lg-flex' }[now.pane]);
        Look(tool, !now.gear ? 'd-none' : now.pane === 'tool' ? 'd-flex' : 'd-none d-lg-flex');

        const close = One('#msPanelClose', body);
        const open = One('#msPanelOpen', body);
        if (close) { Look(close, !now.gear ? 'd-none' : now.pane === 'tool' ? 'd-inline-flex' : 'd-none d-lg-inline-flex'); }
        if (open) { Look(open, !now.gear ? 'd-inline-flex' : now.pane === 'tool' ? 'd-none' : 'd-inline-flex d-lg-none'); }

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


    // 對話清單：照搜尋和種類重新拿左邊的清單
    const Rooms = () => Put(rows, Url(box.dataset.rooms, { find: One('#msFind').value, kind: now.kind, now: now.room }));
    // 文件：重新拿工具欄的文件
    const Files = () => Put(One('#msFiles'), Url(box.dataset.files, { room: now.room, find: now.look, shelf: now.shelf }));
    // 釘選：重新拿工具欄的釘選
    const Pins = () => Put(One('#msPins'), Url(box.dataset.pins, { room: now.room }));

    // 對話內容：讓人員看中間的對話，輸入框寫要傳給誰；重畫時可以留在正在看的那一則，也可以拿到更早的某一則
    function Talk(keep, seek) {
        const view = One('#msScroll', body);
        const line = view ? view.getBoundingClientRect().top : 0;
        const spot = All('.ms-msg', body).find((one) => one.getBoundingClientRect().bottom > line);
        const gap = spot ? spot.getBoundingClientRect().top - line : 0;
        const top = view ? view.scrollTop : 0;
        return Put(body, Url(box.dataset.talk, { room: now.room, count: now.count, seek: seek || '' })).then((got) => {
            if (!got) { return false; }
            now.count = Math.max(All('.ms-msg', body).length, Step);
            note.setAttribute('placeholder', One('#msWho', body).dataset.hint);
            Lay();
            Unsent();
            Ready();
            Marks();
            const drawn = One('#msScroll', body);
            const same = keep && spot ? Msg(spot.dataset.msg) : null;
            drawn.scrollTop = !keep ? drawn.scrollHeight : same ? same.getBoundingClientRect().top - drawn.getBoundingClientRect().top - gap : top;
            return true;
        });
    }

    // 更早的訊息：讓人員往上捲時接著看到更早的，正在看的那一則不動
    function Earlier() {
        const scroll = One('#msScroll', body);
        if (older || !scroll || scroll.dataset.older !== 'true' || scroll.scrollTop > scroll.clientHeight || One('.dropdown-menu.show', body)) { return; }
        older = true;
        now.count += Step;
        Talk(true).then((got) => { older = false; if (got) { Earlier(); } });
    }

    // 工具欄：重新拿開著的那個工具
    const Gear = () => ({ file: Files, pin: Pins, key: () => Promise.resolve() })[now.gear || now.last]();

    // 換對話：讓人員打開一個對話，從最新的一則看起
    function Open(room) {
        if (!note.empty) { Keep(now.room, { text: note.value, files: note.files, mode: now.mode, said: '' }); }
        now.room = room;
        now.pane = 'talk';
        now.mode = { kind: '', id: 0 };
        now.look = '';
        now.shelf = '';
        now.count = Step;
        One('#msLook').value = '';
        note.Clear();
        Bar('');
        Lay();
        One('#msFind').value = '';
        return Settle(() => Promise.all([Talk(false), Rooms(), Files(), Pins()]));
    }

    // 打字框：對話打開、還能傳時才能打字；修改時送出那一顆換成「儲存」，還有沒送完的就轉圈
    function Ready() {
        const who = One('#msWho', body);
        const edit = now.mode.kind === 'edit';
        const off = !who || who.dataset.found !== 'true' || who.dataset.closed === 'true';
        note.toggleAttribute('disabled', off);
        note.toggleAttribute('sending', now.sending > 0);
        note.toggleAttribute('save', edit);
        note.setAttribute('send', edit ? '儲存' : '送出');
        One('#msEmojiOpen').disabled = off;
    }

    // 打字框歸位：回到傳新的一則
    function Calm() {
        now.mode = { kind: '', id: 0 };
        note.value = '';
        Bar('');
        Marks();
        Ready();
        note.focus();
    }

    // 亮著的訊息：讓人員看出正在回覆、修改哪一則
    const Marks = () => All('.ms-msg', body).forEach((one) => one.classList.toggle('ms-on', String(now.mode.id) === one.dataset.msg));

    // 圖的大小：量出圖片的寬和高，不是圖片的是 0
    const Measure = (one) => (one.type.startsWith('image/') ? createImageBitmap(one).then((map) => ({ width: map.width, height: map.height }), () => ({ width: 0, height: 0 })) : Promise.resolve({ width: 0, height: 0 }));

    // 留著還沒送的：讓一個對話打到一半的、沒送成的，換到別的對話再回來時都還在
    function Keep(room, left) {
        const had = unsent.get(room) || { text: '', files: [], mode: { kind: '', id: 0 }, said: '' };
        unsent.set(room, { text: [left.text, had.text].filter(Boolean).join('\n'), files: left.files.concat(had.files), mode: had.mode.kind === '' ? left.mode : had.mode, said: left.said || had.said });
    }

    // 還沒送的：讓人員在那個對話的打字框拿回字、檔案和正在回覆的那一則
    function Unsent() {
        const left = unsent.get(now.room);
        if (!left) { return; }
        unsent.delete(now.room);
        note.value = [left.text, note.value].filter(Boolean).join('\n');
        note.files = left.files.concat(note.files);
        if (now.mode.kind === '') { now.mode = left.mode; }
        Marks();
        Bar(left.said);
        Ready();
    }

    // 送出：讓人員傳字和檔案，或存好修改的那一則；一件一件送，有一件沒送成就停下來，剩下的放回打字框
    function Send() {
        const text = note.value.trim();
        const mode = now.mode;
        const files = note.files;
        const room = now.room;
        Emoji(false);
        note.Clear();
        now.mode = { kind: '', id: 0 };
        Bar('');
        Marks();
        Ready();

        const said = mode.kind === 'edit' ? [() => Post(box.dataset.edit, { message_id: mode.id, text })]
            : text ? [(reply_id) => Post(box.dataset.send, { room, text, reply_id })] : [];
        const steps = said.concat(files.map((one) => (reply_id) => Measure(one).then((size) => Post(box.dataset.attach, { room, ...size, reply_id, file: one }))));
        let sent = 0;

        now.sending += 1;
        Ready();
        queue = queue.then(() => steps.reduce((line, step, at) => line.then((fine) => fine && step(at === 0 && mode.kind === 'reply' ? mode.id : '').then((done) => {
            sent += done ? 1 : 0;
            return Boolean(done);
        })), Promise.resolve(true))).then((fine) => {
            const gone = Math.max(sent - said.length, 0);
            if (!fine) {
                Keep(room, { text: sent < said.length ? text : '', files: files.slice(gone), mode: sent === 0 ? mode : { kind: '', id: 0 }, said: now.said });
                Unsent();
            }
        }).then(() => {
            now.sending -= 1;
            return now.sending === 0 ? Settle(() => Promise.all([Talk(mode.kind === 'edit'), Rooms(), Gear()])) : null;
        }).then(() => {
            Ready();
            if (!note.hasAttribute('disabled')) { note.focus(); }
            if (now.sending === 0 && again) { again = false; Sync(); }
        });
    }


    // 找一則：拿畫面上那一則訊息
    const Msg = (id) => One('[data-msg="' + id + '"]', body);

    // 舊的複製：剪貼簿不給寫時照樣複製得到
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
        held.focus();
        return done;
    }

    // 複製字：讓人員把字放進剪貼簿，不行時寫出來
    const Copy = (text) => (navigator.clipboard ? navigator.clipboard.writeText(text) : Promise.reject(new Error('no clipboard')))
        .then(() => true, () => Older(text))
        .then((done) => done || (Bar('這個瀏覽器不讓複製，請自己選取複製'), false));

    // 複製好了：按了複製的那一顆換成打勾 2 秒
    function Tick(button) {
        One('[data-look="icon"]', button).hidden = true;
        One('[data-look="done"]', button).hidden = false;
        setTimeout(() => { One('[data-look="icon"]', button).hidden = false; One('[data-look="done"]', button).hidden = true; }, 2000);
    }

    const acts = {
        reply: (row) => { now.mode = { kind: 'reply', id: Number(row.dataset.msg) }; note.value = ''; Bar(''); Marks(); Ready(); note.focus(); },
        edit: (row) => { now.mode = { kind: 'edit', id: Number(row.dataset.msg) }; note.value = row.dataset.text; Bar(''); Marks(); Ready(); note.focus(); note.box.setSelectionRange(note.value.length, note.value.length); },
        copy: (row) => Copy(row.dataset.text).then((done) => { if (done) { Bar('已複製'); } }),
        pin: (row) => Post(box.dataset.pin, { id: row.dataset.msg }).then((done) => done && Settle(() => Promise.all([Talk(true), Pins()]))),
        unpin: (row) => Post(box.dataset.unpin, { id: row.dataset.msg }).then((done) => done && Settle(() => Promise.all([Talk(true), Pins()]))),
        forward: (row) => { now.moving = Number(row.dataset.msg); One('#msTo').value = ''; Targets(); bootstrap.Modal.getOrCreateInstance(pick).show(); },
        delete: (row) => Post(box.dataset.delete, { id: row.dataset.msg }).then((done) => {
            if (!done) { return null; }
            if (now.mode.id === Number(row.dataset.msg)) { now.mode = { kind: '', id: 0 }; note.value = ''; Ready(); }
            const back = () => Post(box.dataset.restore, { id: done.id }).then((fine) => fine && Settle(() => Promise.all([Talk(true), Rooms(), Gear()])).then(() => Bar('')));
            return Settle(() => Promise.all([Talk(true), Rooms(), Gear()])).then(() => Bar('已刪除一則訊息', back));
        }),
        'copy-user': (row, button) => Secret(row).then((got) => got && Copy(got.text).then((done) => { if (done) { Tick(button); } })),
        'copy-pass': (row, button) => Secret(row).then((got) => got && Copy(got.secret).then((done) => { if (done) { Tick(button); } })),
    };

    // 傳來的帳密：按了複製時才跟站台拿
    const Secret = (row) => ask(Url(box.dataset.secret, { id: row.dataset.msg })).then((back) => back && back.json()).then((got) => (got && got.id ? got : null));

    // 找到那一則：讓人員捲到那一則、那一則亮著
    function Jump(id) {
        now.pane = 'talk';
        now.gear = wide() ? now.gear : '';
        Lay();
        return (Msg(id) ? Promise.resolve() : Talk(true, id)).then(() => {
            const row = Msg(id);
            All('.ms-msg', body).forEach((one) => one.classList.toggle('ms-on', one === row));
            if (row) { row.scrollIntoView({ block: 'center' }); }
        });
    }


    // 轉發的對話框：照搜尋重新拿要轉到哪個對話
    const Targets = () => Put(One('#msToRows'), Url(box.dataset.targets, { find: One('#msTo').value }));
    // 新訊息的對話框：照搜尋重新拿同事，勾了的打勾
    const People = () => Put(One('#msWhomRows'), Url(box.dataset.targets, { find: One('#msWhom').value, people: true, chosen: now.chosen.map((one) => one.peer) }));

    // 新訊息的成員：讓人員看到勾了誰、還能勾幾個，兩個人以上可以取群組名稱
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
        One('#msNewCount').textContent = '成員上限：' + (now.chosen.length + 1) + '/' + box.dataset.most;
        One('#msGroup').hidden = now.chosen.length < 2;
        One('#msGroupName').placeholder = now.chosen.map((one) => one.name).join('、');
        One('#msNewGo').disabled = now.chosen.length === 0;
        One('#msNewGoText').textContent = now.chosen.length < 2 ? '建立訊息' : '建立群組訊息';
    }


    // 位元組：base64 換回位元組
    const Bytes = (text) => Uint8Array.from(atob(text), (char) => char.charCodeAt(0));
    // base64：位元組換成 base64
    const Text64 = (bytes) => btoa(String.fromCharCode(...new Uint8Array(bytes)));
    // 亂數：產生 16 位元組的鹽或初始向量
    const Random = () => crypto.getRandomValues(new Uint8Array(16));

    // 不能加密：用 http 打開站台時瀏覽器不給加密，保險箱那一格寫這一句
    const plain = '用 https 打開站台才能用保險箱';

    // 推出金鑰：用鑰匙在這台瀏覽器推出解開保險箱的金鑰
    const Derive = (typed, salt, rounds) => crypto.subtle.importKey('raw', new TextEncoder().encode(typed), 'PBKDF2', false, ['deriveKey'])
        .then((base) => crypto.subtle.deriveKey({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations: rounds }, base, { name: 'AES-CBC', length: 256 }, false, ['encrypt', 'decrypt']));

    // 解開：用金鑰解開保險箱裡的一段亂碼
    const Unseal = (key, iv, cipher) => crypto.subtle.decrypt({ name: 'AES-CBC', iv: Bytes(iv) }, key, Bytes(cipher)).then((plain) => new TextDecoder('utf-8', { fatal: true }).decode(plain));
    // 鎖住：用金鑰把一段字鎖成亂碼
    function Seal(key, text) {
        const iv = Random();
        return crypto.subtle.encrypt({ name: 'AES-CBC', iv }, key, new TextEncoder().encode(text)).then((cipher) => ({ iv: Text64(iv), cipher: Text64(cipher) }));
    }

    // 一行說明：讓人員看到這一格填什麼，錯了寫原因
    function Say(says, fields, text) {
        One('[data-says]', says).textContent = text || says.dataset.hint;
        One('[data-look="warn"]', says).hidden = !text;
        says.classList.toggle('sp-warn', Boolean(text));
        fields.forEach((field) => field.classList.toggle('is-invalid', Boolean(text)));
    }

    // 送出中：讓人員看到按鈕在轉圈，不會再送一次
    function Busy(button, on) {
        button.disabled = on;
        button.setAttribute('aria-busy', String(on));
        One('[data-look="icon"]', button).hidden = on;
        One('[data-look="busy"]', button).hidden = !on;
    }

    // 解開每一組：把保險箱的每一組帳密解開給畫面用
    const OpenItems = (key, vault) => Promise.all(vault.filter((item) => item.type === 'item').map((item) => Unseal(key, item.iv, item.cipher).then((json) => Object.assign({ name: '', url: '', username: '', password: '', note: '' }, JSON.parse(json), { id: item.id }))));
    // 重新解開：保險箱有變動時重新拿、重新解開
    const Reload = () => ask(box.dataset.vault).then((back) => back && back.json()).then((vault) => vault && now.key && OpenItems(now.key, vault).then((items) => { now.vault = items; Logins(); Lay(); }));

    // 打開保險箱：讓人員用鑰匙打開自己的保險箱，鑰匙不對時寫出來
    function Unlock() {
        const field = One('#msKeyIn');
        const says = One('#msKeySays');
        const typed = field.value;
        const wrong = (text) => { Say(says, [field], text); field.value = ''; field.focus(); };
        if (!window.isSecureContext) { wrong(plain); return; }
        Busy(One('#msUnlock'), true);

        ask(box.dataset.vault).then((back) => back && back.json()).then((vault) => {
            if (!vault) { return null; }
            const lock = vault.find((one) => one.type === 'key');
            if (!lock) { wrong('還沒有保險箱'); return null; }
            return Derive(typed, Bytes(lock.salt), lock.iterations)
                .then((key) => Unseal(key, lock.iv, lock.cipher).then((owner) => {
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

    // 鑰匙檢查：設定鑰匙時找出瀏覽器不能加密、不到 8 個字、兩次不一樣
    function KeyWrong() {
        const typed = One('#msSetKeyIn').value;
        return !window.isSecureContext ? plain : typed.length < 8 ? '鑰匙至少 8 個字' : typed !== One('#msSetKeyTwice').value ? '兩次輸入的鑰匙不一樣' : '';
    }

    // 建保險箱：讓人員第一次設定鑰匙，鑰匙不送出去
    function CreateVault() {
        const fields = [One('#msSetKeyIn'), One('#msSetKeyTwice')];
        const says = One('#msSetKeySays');
        const button = One('#msSetKeyGo');
        const wrong = KeyWrong();
        Say(says, fields, wrong);
        if (wrong) { (wrong === '兩次輸入的鑰匙不一樣' ? fields[1] : fields[0]).focus(); return; }

        const salt = Random();
        Busy(button, true);
        ask(box.dataset.vault).then((back) => back && back.json()).then((vault) => vault && vault.find((one) => one.type === 'account')).then((holder) => holder && Derive(fields[0].value, salt, holder.iterations).then((key) => Seal(key, holder.owner_no).then((sealed) =>
            Post(box.dataset.vaultCreate, { salt: Text64(salt), iv: sealed.iv, cipher: sealed.cipher }).then((done) => {
                if (!done) { Say(says, [], now.said); Bar(''); return; }
                now.key = key;
                now.vault = [];
                now.keyed = true;
                fields.forEach((field) => { field.value = ''; });
                Say(says, fields, '');
                Logins();
                Lay();
            })))).then(() => Busy(button, false));
    }

    // 帳密表單：讓人員新增、編輯一組帳密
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

    // 回帳密：讓人員從表單回到帳密清單
    function Back() {
        const held = login.contains(document.activeElement);
        now.form = false;
        Lay();
        if (held && hand === 'key') { One('#msLoginAdd').focus(); }
    }

    // 顯示密碼：讓人員看、藏表單裡的密碼
    function Show(on) {
        const button = One('#msLoginShow');
        One('#msLoginPass').type = on ? 'text' : 'password';
        button.setAttribute('aria-pressed', String(on));
        button.setAttribute('aria-label', on ? '藏起密碼' : '顯示密碼');
        button.setAttribute('title', on ? '藏起密碼' : '顯示密碼');
        One('[data-look="show"]', button).hidden = on;
        One('[data-look="hide"]', button).hidden = !on;
    }

    // 儲存帳密：讓人員把一組帳密鎖好存進保險箱
    function SaveLogin() {
        const title = One('#msLoginTitle');
        const says = One('#msLoginTitleSays');
        const button = One('#msLoginSave');
        const old = (now.vault || []).find((one) => one.id === now.editing);
        if (title.value.trim() === '') { Say(says, [title], '要填名稱'); title.focus(); return; }

        const item = { name: title.value.trim(), url: One('#msLoginUrl').value.trim(), username: One('#msLoginUser').value, password: One('#msLoginPass').value, note: old ? old.note : '' };
        Busy(button, true);
        Seal(now.key, JSON.stringify(item)).then((sealed) => Post(box.dataset.vaultSave, { item_id: now.editing || '', iv: sealed.iv, cipher: sealed.cipher }).then((done) => {
            if (!done) { Say(says, [], now.said); Bar(''); return null; }
            return Reload().then(() => Back());
        })).then(() => Busy(button, false));
    }

    // 刪除帳密：讓人員刪掉正在編輯的那一組，10 秒內可以復原
    function DropLogin() {
        const one = (now.vault || []).find((each) => each.id === now.editing);
        const button = One('#msLoginDrop');
        if (!one) { return; }
        Busy(button, true);
        Post(box.dataset.vaultRemove, { id: one.id }).then((done) => {
            if (!done) { Say(One('#msLoginTitleSays'), [], now.said); Bar(''); return null; }
            Gone({ id: done.id, name: one.name });
            return Reload().then(() => Back());
        }).then(() => Busy(button, false));
    }

    // 刪掉的帳密：讓人員看到剛刪了哪一組和復原
    function Gone(gone) {
        clearTimeout(goneTimer);
        now.gone = gone;
        goneTimer = gone ? setTimeout(() => Gone(null), Number(document.body.dataset.undo) * 1000) : 0;
        Untip(One('#msLoginBar'));
        One('#msLoginBarText').textContent = gone ? '已刪除「' + gone.name + '」' : '';
        One('#msLoginBar').hidden = !gone;
    }

    // 帳密清單：讓人員看保險箱的每一組，登入、複製、傳到對話
    function Logins() {
        One('#msLoginEmpty').hidden = !(now.vault && now.vault.length === 0);
        Untip(One('#msLoginRows'));
        One('#msLoginRows').replaceChildren(...(now.vault || []).map((one) => {
            const row = One('#msLoginRow').content.firstElementChild.cloneNode(true);
            One('[data-field="name"]', row).textContent = one.name;
            One('[data-field="user"]', row).textContent = one.username;
            All('[data-login]', row).forEach((button) => {
                const icon = button.innerHTML;
                const tick = () => { button.innerHTML = '<i data-lucide="check" aria-hidden="true"></i>'; window.lucide.createIcons(); setTimeout(() => { button.innerHTML = icon; window.lucide.createIcons(); }, 2000); };
                const run = {
                    edit: () => Edit(one),
                    open: () => { if (one.url) { window.open(/^https?:\/\//i.test(one.url) ? one.url : 'https://' + one.url, '_blank', 'noopener'); } Copy(one.username).then((done) => done && tick()); },
                    user: () => Copy(one.username).then((done) => done && tick()),
                    pass: () => Copy(one.password).then((done) => done && tick()),
                    send: () => Post(box.dataset.card, { room: now.room, name: one.name, text: one.username, secret_plain: one.password })
                        .then((done) => { if (!done) { return null; } now.pane = 'talk'; now.gear = wide() ? now.gear : ''; Lay(); return Settle(() => Promise.all([Talk(false), Rooms(), Gear()])); }),
                }[button.dataset.login];
                button.addEventListener('click', run);
            });
            return row;
        }));
        window.lucide.createIcons();
    }

    // 對話版本：拿每個對話現在的版本
    const Versions = () => ask(box.dataset.marks).then((back) => back && back.json()).then((list) => list && Object.fromEntries(list.map((one) => [one.room_key, one.mark])));

    // 自己做完一件事：記下版本再重畫，推來同一件事時不再重畫
    const Settle = (redraw) => Versions().then((marks) => redraw().then((back) => { if (marks) { now.seen = marks; synced = Date.now(); } return back; }));

    // 同步：讓人員看到別人改過的對話和清單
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
            if (again) { again = false; Sync(); }
        });
        return syncing;
    }

    // 即時更新：讓畫面收到站台推來的變動
    function Listen() {
        stream = new EventSource(box.dataset.stream);
        stream.addEventListener('open', Sync);
        stream.addEventListener('message', Sync);
    }

    // 表情：讓表情選單開在按鈕旁邊、整個看得到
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
        One('[data-emoji]', emoji).focus();
    }

    One('#msFind').addEventListener('input', () => { clearTimeout(findTimer); findTimer = setTimeout(Rooms, 250); });
    rows.addEventListener('click', (event) => {
        const one = event.target.closest('[data-room]');
        if (one) { Open(one.dataset.room); }
    });

    All('[data-kind]', side).forEach((item) => item.addEventListener('click', () => {
        now.kind = item.dataset.kind;
        All('[data-kind]', side).forEach((one) => { one.classList.toggle('active', one === item); one.setAttribute('aria-checked', String(one === item)); });
        One('#msListName').textContent = One('span:last-child', item).textContent + '對話';
        One('#msTools').dataset.on = String(now.kind !== 'all');
        Rooms();
    }));

    One('#msNewOpen').addEventListener('click', () => {
        now.chosen = [];
        One('#msWhom').value = '';
        One('#msGroupName').value = '';
        Chosen();
        People();
        bootstrap.Modal.getOrCreateInstance(fresh).show();
    });
    [fresh, pick].forEach((one) => one.addEventListener('show.bs.modal', () => Untip(document)));
    fresh.addEventListener('shown.bs.modal', () => One('#msWhom').focus());
    One('#msWhom').addEventListener('input', () => { clearTimeout(whomTimer); whomTimer = setTimeout(People, 250); });
    One('#msWhomRows').addEventListener('change', (event) => {
        const one = event.target;
        now.chosen = one.checked ? now.chosen.concat({ peer: one.dataset.peer, name: one.dataset.name }) : now.chosen.filter((each) => each.peer !== one.dataset.peer);
        Chosen();
        People();
    });
    One('#msNewForm').addEventListener('submit', (event) => {
        event.preventDefault();
        if (now.chosen.length === 0) { return; }
        const form = event.target;
        window.Sending(form, true, event.submitter);
        Post(box.dataset.group, { member_ids: now.chosen.map((one) => one.peer), name: One('#msGroupName').value }).then((done) => {
            if (!done) { One('#msWhomHelp').textContent = now.said; One('#msWhomHelp').className = 'sp-warn'; Bar(''); return; }
            One('#msWhomHelp').textContent = '把同事加進對話';
            One('#msWhomHelp').className = 'sp-cap';
            bootstrap.Modal.getOrCreateInstance(fresh).hide();
            const group = done.id.startsWith('g');
            if (now.kind === (group ? 'one' : 'group')) { One('[data-kind="all"]', side).click(); }
            Open(done.id);
        }).finally(() => window.Sending(form, false));
    });

    pick.addEventListener('shown.bs.modal', () => One('#msTo').focus());
    One('#msTo').addEventListener('input', () => { clearTimeout(toTimer); toTimer = setTimeout(Targets, 250); });
    One('#msToRows').addEventListener('click', (event) => {
        const one = event.target.closest('[data-room]');
        if (!one) { return; }
        Post(box.dataset.forward, { source_id: now.moving, room: one.dataset.room }).then((done) => {
            bootstrap.Modal.getOrCreateInstance(pick).hide();
            if (!done) { return; }
            Settle(() => Promise.all([one.dataset.room === now.room ? Talk(false) : Promise.resolve(), Rooms(), Gear()])).then(() => Bar(done.message));
        });
    });

    body.addEventListener('click', (event) => {
        const act = event.target.closest('[data-act]');
        const row = event.target.closest('.ms-msg');
        if (event.target.closest('#msBack')) { now.pane = 'list'; Lay(); return; }
        if (event.target.closest('#msPanelClose')) { now.gear = ''; now.pane = 'talk'; Lay(); return; }
        if (event.target.closest('#msPanelOpen')) { now.gear = now.last; now.pane = 'tool'; Lay(); Gear(); return; }
        if (act && row) { bootstrap.Tooltip.getInstance(act)?.dispose(); acts[act.dataset.act](row, act); return; }
        if (row && !event.target.closest('a, button')) {
            All('.ms-msg.ms-on', body).filter((one) => one !== row).forEach((one) => one.classList.remove('ms-on'));
            row.classList.toggle('ms-on');
            if (row.classList.contains('ms-on')) { One('.ms-acts', row)?.scrollIntoView({ block: 'nearest' }); }
        }
    });
    document.addEventListener('click', (event) => {
        if (!event.target.closest('.ms-msg, [data-jump]')) { Marks(); }
        if (emoji.classList.contains('show') && !event.target.closest('#msEmoji, #msEmojiOpen')) { Emoji(false); }
    });

    note.addEventListener('send', Send);
    One('#msCalm').addEventListener('click', Calm);
    One('#msUndo').addEventListener('click', () => {
        const undo = now.undo;
        now.undo = null;
        undo();
    });
    One('#msEmojiOpen').addEventListener('click', () => Emoji(!emoji.classList.contains('show')));
    emoji.addEventListener('click', (event) => {
        const one = event.target.closest('[data-emoji]');
        if (!one) { return; }
        const char = one.dataset.emoji;
        const from = note.box.selectionStart;
        const to = note.box.selectionEnd;
        note.value = note.value.slice(0, from) + char + note.value.slice(to);
        note.focus();
        note.box.setSelectionRange(from + char.length, from + char.length);
    });
    [emoji, One('#msEmojiOpen')].forEach((one) => one.addEventListener('keydown', (event) => {
        if (event.key !== 'Escape' || !emoji.classList.contains('show')) { return; }
        Emoji(false);
        One('#msEmojiOpen').focus();
    }));
    window.addEventListener('resize', () => Emoji(false));
    One('#main').addEventListener('scroll', () => Emoji(false));
    body.addEventListener('scroll', Earlier, true);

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
        if (event.target.closest('#msLoginUndo')) { const gone = now.gone; Gone(null); Post(box.dataset.vaultRestore, { id: gone.id }).then((done) => done && Reload()); return; }
        if (jump) { Jump(jump.dataset.jump); return; }
        if (shelf) { now.shelf = shelf.dataset.shelf; Files(); return; }
        if (unpin) { Post(box.dataset.unpin, { id: unpin.dataset.unpin }).then((done) => done && Promise.all([Talk(true), Pins()])); }
    });
    One('#msKey').addEventListener('submit', (event) => { event.preventDefault(); Unlock(); });
    One('#msKeyIn').addEventListener('input', () => Say(One('#msKeySays'), [One('#msKeyIn')], ''));

    One('#msSetKey').addEventListener('submit', (event) => { event.preventDefault(); CreateVault(); });
    ['#msSetKeyIn', '#msSetKeyTwice'].forEach((name) => One(name).addEventListener('input', () => {
        if (One('#msSetKeySays').classList.contains('sp-warn')) { Say(One('#msSetKeySays'), [One('#msSetKeyIn'), One('#msSetKeyTwice')], KeyWrong()); }
    }));

    document.addEventListener('keydown', () => { hand = 'key'; }, true);
    document.addEventListener('pointerdown', () => { hand = 'pointer'; }, true);
    login.addEventListener('keydown', (event) => { if (event.key === 'Escape') { event.preventDefault(); Back(); } });
    One('#msLoginTitle').addEventListener('input', () => {
        if (One('#msLoginTitleSays').classList.contains('sp-warn')) { Say(One('#msLoginTitleSays'), [One('#msLoginTitle')], One('#msLoginTitle').value.trim() === '' ? '要填名稱' : ''); }
    });
    One('#msLoginShow').addEventListener('click', () => Show(One('#msLoginPass').type === 'password'));
    One('#msLoginDrop').addEventListener('click', DropLogin);
    One('#FormDataLogin').addEventListener('submit', (event) => { event.preventDefault(); SaveLogin(); });
    One('#msLook').addEventListener('input', () => { clearTimeout(lookTimer); lookTimer = setTimeout(() => { now.look = One('#msLook').value; Files(); }, 250); });

    body.addEventListener('hidden.bs.dropdown', () => { if (again) { again = false; Sync(); } });
    document.addEventListener('visibilitychange', () => { if (!document.hidden) { Sync(); } });
    setInterval(() => {
        const open = stream && stream.readyState === EventSource.OPEN;
        if (stream && stream.readyState === EventSource.CLOSED) { Listen(); }
        if (!open || Date.now() - synced >= 60000) { Sync(); }
    }, 10000);

    Lay();
    Ready();
    Logins();
    Settle(() => Promise.all([Talk(false), Rooms(), Files(), Pins()])).then(Listen);
})();
