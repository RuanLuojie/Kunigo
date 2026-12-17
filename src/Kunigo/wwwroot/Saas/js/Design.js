'use strict';

// Design（Areas/Saas/Views/Design/Index.cshtml）：客戶看 Design、說哪裡要改、說可以了；公司的人在同一頁回覆、標改好了。
// 版本和確認（_Top）、留言（_Notes）都由站台畫好，這裡跟站台要、換上去；每做一件事就送到站台，再要一次新的。
// 中間那一格是隔離的，裡面的 DesignFrame.js 用訊息說有哪幾張畫面、指了哪裡；這裡用訊息叫它只留一張、畫上號碼。
(function () {
    const page = document.getElementById('design');
    const by = (id) => document.getElementById(id);
    const frame = by('dsFrame');
    const notes = by('dsNotes');
    const topBar = by('dsTop');
    const text = by('dsBox');
    const who = by('dsWho');
    const say = by('dsSay');
    const token = page.querySelector('input[name="__RequestVerificationToken"]').value;
    const staff = page.dataset.key === '';

    // 這台瀏覽器的代號：自己寫的留言才改得了、刪得了；名字填過就記著
    const Kept = (key, first) => { const value = localStorage.getItem(key) || first; localStorage.setItem(key, value); return value; };
    const me = Kept('design-me', crypto.randomUUID());
    who.value = localStorage.getItem('design-who') || who.value;

    // 看哪一版（空的是最新的）、哪一頁（檔）、哪一張（空的是整頁）、有哪幾頁、這一頁有哪幾張、哪幾張跟上一版不一樣、正在寫哪一種、指了哪裡、是不是 Full、選的寬度
    const at = { v: page.dataset.at, page: '', screen: '', pages: [], screens: [], changed: [], mode: { type: 'new', id: 0, name: '' }, point: null, ready: false, shown: '', go: '', full: false, wide: '' };

    const Url = (name, more) => page.dataset[name] + '?' + new URLSearchParams({ key: page.dataset.key, case: page.dataset.case, me, ...more });
    const Get = (url) => fetch(url, { cache: 'no-store' }).then((back) => (back.ok && !back.redirected ? back.text() : undefined)).catch(() => undefined);
    // 送一件事：站台回 { kind, message }；連不上時也回這個形狀
    const Send = (name, values, files) => {
        const sent = new FormData();
        Object.entries({ __RequestVerificationToken: token, key: page.dataset.key, case: page.dataset.case, me, ...values }).forEach(([key, value]) => sent.append(key, value));
        (files || []).forEach((file) => sent.append('file', file));
        return fetch(page.dataset[name], { method: 'POST', body: sent }).then((back) => (back.ok && !back.redirected ? back.json() : Promise.reject(back)))
            .catch(() => ({ kind: 'error', message: page.dataset.lost }));
    };
    const Tell = (message) => { if (at.ready) frame.contentWindow.postMessage({ design: message }, '*'); };
    const Icons = () => window.lucide.createIcons();

    // ── 版本和確認 ────────────────────
    const Picked = () => topBar.querySelector('[data-v="' + at.v + '"]');
    const Version = () => {
        topBar.querySelectorAll('[data-v]').forEach((one) => one.classList.toggle('active', one.dataset.v === at.v));
        topBar.querySelector('[data-role="version"]').textContent = '第 ' + at.v + ' 版';
        // 只有現在最新的那一版能確認
        const old = at.v !== topBar.querySelector('[data-now]').dataset.now;
        topBar.querySelectorAll('[data-do="agree"]').forEach((one) => { one.disabled = old; one.title = old ? '換到最新的一版才能確認' : ''; });
    };
    let topHtml = '';
    const Top = async () => {
        const html = await Get(Url('top'));
        if (html === undefined) return false;
        if (html === topHtml || topBar.querySelector('.show')) return true;
        // 本來就看著最新的那一版，又給了新的一版：換到新的；選了舊版的留在舊版
        const before = topBar.querySelector('[data-now]');
        const latest = before && before.dataset.now === at.v;
        topHtml = html;
        // 網址停用了：重新打開這一頁，站台會說不能用了
        if (!html.includes('data-now')) { window.location.reload(); return true; }
        topBar.innerHTML = html;
        Icons();
        const now = topBar.querySelector('[data-now]').dataset.now;
        if (!Picked() || (latest && now !== at.v)) at.v = now;
        Version();
        if (at.v !== at.shown) Load();
        return true;
    };

    // ── 中間那一格 ────────────────────
    // 看一版：有網頁、圖片的放在那一格；網址、其他檔案寫名稱和「打開」「下載」
    const Site = (v, file) => [page.dataset.site, v, ...file.split('/').map(encodeURIComponent)].join('/') + '?page';
    // 打開一頁：整格換掉，不多記一筆「上一頁」
    const Open = (file, screen) => {
        Object.assign(at, { page: file, screen, ready: false, screens: [], changed: [] });
        frame.contentWindow.location.replace(Site(at.v, file));
    };
    const Load = () => {
        const { kind, name, href, pages } = Picked().dataset;
        at.shown = at.v;
        at.pages = JSON.parse(pages);
        const shown = kind === 'page';
        frame.hidden = !shown;
        if (!shown) Full(false);
        by('dsCard').hidden = shown;
        by('dsPoint').disabled = !shown;
        find.disabled = false;
        ['dsAgain', 'dsWide'].forEach((id) => { by(id).disabled = !shown; });
        by('dsCardName').textContent = name;
        by('dsCardOpen').hidden = kind !== 'link';
        by('dsCardDown').hidden = kind !== 'file';
        [by('dsCardOpen'), by('dsCardDown')].forEach((one) => { one.href = href; });
        by('dsCardDown').download = name;
        // 換一版：留在同一頁；那一版沒有這一頁就從第一頁開始
        const same = at.pages.some((one) => one.file === at.page);
        if (shown) Open(same ? at.page : at.pages[0].file, same ? at.screen : ''); else Object.assign(at, { page: '', screen: '', screens: [], changed: [], ready: false });
        List();
        To();
        Stop();
    };
    // 跟上一版比：上一版放進看不見的一格，拿它每一張的特徵來對
    const Compare = (mine) => {
        document.querySelectorAll('.ds-before').forEach((one) => one.remove());
        const items = [...topBar.querySelectorAll('[data-v]')];
        const last = items[items.indexOf(Picked()) + 1];
        if (!last || !JSON.parse(last.dataset.pages).some((one) => one.file === at.page)) return;
        const hidden = document.createElement('iframe');
        hidden.className = 'ds-before position-absolute invisible';
        hidden.setAttribute('sandbox', 'allow-scripts');
        hidden.setAttribute('aria-hidden', 'true');
        hidden.tabIndex = -1;
        hidden.style.width = frame.clientWidth + 'px';
        const file = at.page;
        const Back = (event) => {
            if (event.source !== hidden.contentWindow || !event.data || !event.data.design || event.data.design.do !== 'ready') return;
            const old = new Map(event.data.design.screens.map((one) => [one.name, one.sign]));
            if (at.page === file) at.changed = mine.filter((one) => old.get(one.name) !== one.sign).map((one) => ({ screen: one.name, mark: old.has(one.name) ? '有改' : '新的' }));
            window.removeEventListener('message', Back);
            hidden.remove();
            List();
        };
        window.addEventListener('message', Back);
        page.append(hidden);
        hidden.src = Site(last.dataset.v, file);
    };
    // 換到一頁的一張：在同一頁就叫那一格只留那一張，不同頁就打開那一頁
    const Screen = (file, name) => {
        if (file === at.page && at.ready) { at.screen = name; Tell({ do: 'show', screen: name }); } else Open(file, name);
        List();
        const active = by('dsScreens').querySelector('.active');
        if (active) active.scrollIntoView({ block: 'nearest' });
        To();
    };
    // 左邊的清單。只有一頁：全部，和每一張；很多頁：一頁一個，正在看的那一頁底下是它的每一張
    const Rows = () => {
        const inner = at.screens.filter((one) => one !== '').map((screen) => ({ page: at.page, screen, name: screen }));
        if (at.pages.length < 2) return [{ page: at.page, screen: '', name: '全部', mark: '' }, ...inner];
        return at.pages.flatMap((one) => [{ page: one.file, screen: '', name: one.name, mark: one.mark }, ...(one.file === at.page ? inner.map((two) => ({ ...two, deep: true })) : [])]);
    };
    const Place = (file, screen) => {
        const name = at.pages.length > 1 ? (at.pages.find((one) => one.file === file) || { name: '' }).name : '';
        return [name, screen].filter((one) => one !== '').join('，');
    };
    // 名稱「管理 › 人員」：寫在「管理」那一組底下的「人員」
    const Split = (row) => { const cut = row.deep ? -1 : row.name.indexOf(' › '); return cut < 0 ? ['', row.name] : [row.name.slice(0, cut), row.name.slice(cut + 3)]; };
    // 每一個右邊的數字是還沒改好的留言。項目沒變時只改那幾項的樣子，不重做，按到一半的才不會被換掉
    const find = by('dsFind');
    const List = () => {
        const open = [...notes.querySelectorAll('[data-state="open"]')].map((one) => one.dataset);
        const rows = Rows();
        const side = by('dsScreens');
        const made = JSON.stringify(rows.map((row) => [row.page, row.screen, row.name]));
        if (made !== side.dataset.made) {
            side.dataset.made = made;
            let last = '';
            side.replaceChildren(...rows.flatMap((row) => {
                const [group, name] = Split(row);
                const one = by('dsScreen').content.firstElementChild.cloneNode(true);
                one.querySelector('[data-role="name"]').textContent = name;
                one.title = row.name;
                one.addEventListener('click', () => { Screen(row.page, row.screen); Shut('dsSide'); });
                const head = by('dsGroup').content.firstElementChild.cloneNode(true);
                head.textContent = group;
                const fresh = !row.deep && group !== '' && group !== last;
                last = row.deep ? last : group;
                one.dataset.level = (last !== '' ? 1 : 0) + (row.deep ? 1 : 0);
                return fresh ? [head, one] : [one];
            }));
        }
        const items = [...side.querySelectorAll('.ds-pick')];
        rows.forEach((row, index) => {
            const role = (key) => items[index].querySelector('[data-role="' + key + '"]');
            const changed = at.changed.find((one) => one.screen === row.screen && one.screen !== '' && row.page === at.page);
            role('mark').textContent = changed ? changed.mark : row.mark || '';
            role('num').textContent = String(open.filter((one) => one.page === row.page && (row.screen === '' || one.screen === row.screen)).length || '');
            items[index].classList.toggle('active', row.page === at.page && row.screen === at.screen);
            items[index].hidden = !row.name.toLowerCase().includes(find.value.trim().toLowerCase());
        });
        // 一組裡一個都沒找到：那一組的名稱也收起來
        side.querySelectorAll('.ds-group').forEach((head) => {
            let next = head.nextElementSibling;
            while (next && !next.classList.contains('ds-group') && next.hidden) next = next.nextElementSibling;
            head.hidden = !next || next.classList.contains('ds-group');
        });
        by('dsNone').hidden = items.some((one) => !one.hidden);
        by('dsNone').textContent = '找不到「' + find.value.trim() + '」';
        const here = rows.findIndex((row) => row.page === at.page && row.screen === at.screen);
        const words = Place(at.page, at.screen) || (at.pages.length > 1 ? '—' : '全部');
        document.querySelectorAll('[data-here]').forEach((one) => { one.textContent = one.dataset.here === 'short' ? words.split(/ › |，/).pop() : words; one.title = words; });
        by('dsPrev').disabled = here <= 0;
        by('dsNext').disabled = here < 0 || here >= rows.length - 1;
        by('dsPrev').onclick = () => Screen(rows[here - 1].page, rows[here - 1].screen);
        by('dsNext').onclick = () => Screen(rows[here + 1].page, rows[here + 1].screen);
    };
    find.addEventListener('input', List);
    const Pins = () => Tell({ do: 'pins', rows: at.full ? [] : [...notes.querySelectorAll('.ds-note')].filter((one) => one.dataset.page === at.page && one.dataset.x !== '' && one.dataset.state === notes.dataset.show)
        .map((one) => ({ id: one.dataset.id, no: one.dataset.no, screen: one.dataset.screen, spot: one.dataset.spot, x: Number(one.dataset.x), y: Number(one.dataset.y), done: one.dataset.state === 'done' }))
        .concat(at.point && at.point.page === at.page ? [{ id: 'new', no: '+', screen: at.point.screen, spot: at.point.spot, x: at.point.x, y: at.point.y, done: false }] : []) });

    // 寬螢幕時左右兩邊收起、打開，記著下次一樣；蓋上來的那一種不受影響
    const Fold = (id, shut) => {
        const button = page.querySelector('[data-fold="' + id + '"]');
        by(id).classList.toggle(id === 'dsSide' ? 'd-lg-none' : 'd-xl-none', shut);
        button.setAttribute('aria-expanded', String(!shut));
        button.title = (shut ? '打開' : '收起') + button.getAttribute('aria-label');
        localStorage.setItem('design-fold-' + id, shut ? '1' : '');
    };
    page.querySelectorAll('[data-fold]').forEach((one) => {
        Fold(one.dataset.fold, localStorage.getItem('design-fold-' + one.dataset.fold) === '1');
        one.addEventListener('click', () => Fold(one.dataset.fold, one.getAttribute('aria-expanded') === 'true'));
    });

    // Full：只留 Design，佔滿整個視窗；離開後回到原本的寬度和兩邊
    const Full = (on) => {
        if (on === at.full) return;
        at.full = on;
        page.querySelectorAll('[data-around]').forEach((one) => one.classList.toggle('d-none', on));
        by('dsLeave').hidden = !on;
        frame.style.width = on ? '' : at.wide;
        Pins();
        by(on ? 'dsLeaveGo' : 'dsWide').focus({ focusVisible: false });
    };
    by('dsFull').addEventListener('click', () => Full(true));
    by('dsLeaveGo').addEventListener('click', () => Full(false));
    document.addEventListener('keydown', (event) => { if (event.key === 'Escape') Full(false); });

    // 窄螢幕時左右兩邊是蓋上來的：開、關；寬螢幕時收著的打開
    const Shut = (id) => { const pane = window.bootstrap.Offcanvas.getInstance(by(id)); if (pane) pane.hide(); };
    const Pull = (id) => { if (getComputedStyle(by(id)).position === 'fixed') window.bootstrap.Offcanvas.getOrCreateInstance(by(id)).show(); else Fold(id, false); };

    const Stop = () => { by('dsPointing').hidden = true; Tell({ do: 'point', on: false }); };
    window.addEventListener('message', (event) => {
        if (event.source !== frame.contentWindow || !event.data || !event.data.design) return;
        const got = event.data.design;
        ({
            ready: () => {
                at.ready = true;
                // 在裡面按連結換了頁：這一頁整個看
                if (got.page !== at.page) Object.assign(at, { page: got.page, screen: '', changed: [] });
                at.screens = got.screens.map((one) => one.name);
                if (!at.screens.includes(at.screen)) at.screen = '';
                if (at.screen !== '') Tell({ do: 'show', screen: at.screen });
                Pins();
                List();
                To();
                if (at.go !== '') Tell({ do: 'go', id: at.go });
                at.go = '';
                Compare(got.screens);
            },
            picked: () => {
                by('dsPointing').hidden = true;
                at.point = { page: at.page, screen: got.screen, spot: got.spot, x: got.x, y: got.y };
                Pins();
                To();
                Pull('dsTalk');
                text.focus();
            },
            cancel: () => { Stop(); Pull('dsTalk'); },
            leave: () => Full(false),
            pin: () => { if (got.id !== 'new') { Mark(got.id); Pull('dsTalk'); } }
        })[got.do]();
    });

    by('dsAgain').addEventListener('click', () => {
        const { file } = at.pages[0];
        Tell({ do: 'again', to: Site(at.v, file) });
        Object.assign(at, { page: file, screen: '', ready: false, screens: [], changed: [] });
        List();
        To();
    });
    document.querySelectorAll('[data-wide]').forEach((one) => one.addEventListener('click', () => {
        document.querySelectorAll('[data-wide]').forEach((two) => two.classList.toggle('active', two === one));
        by('dsWideName').textContent = one.textContent;
        at.wide = one.dataset.wide === '' ? '' : one.dataset.wide + 'px';
        frame.style.width = at.wide;
    }));

    // ── 留言 ────────────────────
    let notesHtml = '';
    const Notes = async () => {
        const html = await Get(Url('notes'));
        if (html === undefined) return false;
        if (html === notesHtml) return true;
        const on = notes.querySelector('.ds-note.active');
        notesHtml = html;
        notes.innerHTML = html;
        Icons();
        const sum = notes.querySelector('[data-open]').dataset;
        document.querySelectorAll('[data-num]').forEach((one) => { one.textContent = sum[one.dataset.num] === '0' ? '' : ' ' + sum[one.dataset.num]; });
        if (on) notes.querySelectorAll('[data-id="' + on.dataset.id + '"]').forEach((one) => one.classList.add('active'));
        Pins();
        List();
        return true;
    };
    const Fresh = async () => (await Top()) && Notes();
    // 按到一則：那一則亮起來，中間換到那一張、捲到它的號碼
    const Mark = (id) => {
        notes.querySelectorAll('.ds-note').forEach((one) => one.classList.toggle('active', one.dataset.id === id));
        const one = notes.querySelector('.ds-note.active');
        one.scrollIntoView({ block: 'nearest' });
        const { page: file, screen, made } = one.dataset;
        const has = at.pages.some((two) => two.file === file);
        // 在別頁：打開那一頁，打開後再捲到它的號碼
        if (has && file !== at.page) { at.go = id; Screen(file, screen); return; }
        if (has && screen !== at.screen && (screen === '' || at.screens.includes(screen))) Screen(file, screen);
        Tell({ do: 'go', id });
        // 這一版沒有那一頁、那一張了：換到它寫的那一版
        if ((!has || (screen !== '' && !at.screens.includes(screen))) && made !== at.v && topBar.querySelector('[data-v="' + made + '"]')) {
            Object.assign(at, { v: made, page: file, screen, go: id });
            Version();
            Load();
        }
    };
    document.querySelectorAll('[name="dsShow"]').forEach((one) => one.addEventListener('change', () => { notes.dataset.show = one.value; Pins(); }));

    // 上面那一行寫正在回覆哪一則、修改哪一則、已指出位置；平常寫新的一則時沒有這一行
    const To = () => {
        const { type, name } = at.mode;
        by('dsTo').textContent = type === 'reply' ? '回覆 ' + name : type === 'edit' ? '修改 ' + name : '已指出位置';
        by('dsToRow').hidden = type === 'new' && !at.point;
        by('dsPoint').hidden = type !== 'new';
        text.toggleAttribute('files', type !== 'edit');
        text.toggleAttribute('save', type === 'edit');
        text.setAttribute('send', type === 'edit' ? '儲存' : '送出');
    };
    // 回到寫新的一則；words 是本來寫到一半的那一則（先去回覆、修改別的時收著），沒有就是空的
    let kept = null;
    const Clear = () => {
        const { point, files, words } = kept || { point: null, files: [], words: '' };
        kept = null;
        Object.assign(at, { mode: { type: 'new', id: 0, name: '' }, point });
        text.Clear();
        text.value = words;
        text.files = files;
        say.textContent = '';
        Pins();
        To();
    };
    const Mode = (type, id, name, words) => {
        kept = at.mode.type === 'new' ? { point: at.point, files: text.files, words: text.value } : kept;
        Object.assign(at, { mode: { type, id, name }, point: null });
        text.Clear();
        text.value = words;
        say.textContent = '';
        Pins();
        To();
        text.focus();
    };
    // 取消：回覆、修改的不寫了；寫新的一則時只拿掉指的位置，打的字留著
    by('dsToClear').addEventListener('click', () => { if (at.mode.type === 'new') { at.point = null; Pins(); To(); } else Clear(); });
    text.addEventListener('input', () => { say.textContent = ''; });
    by('dsPoint').addEventListener('click', () => {
        Shut('dsTalk');
        by('dsPointing').hidden = false;
        Tell({ do: 'point', on: true });
    });
    by('dsPointStop').addEventListener('click', () => { Stop(); Pull('dsTalk'); });

    // 名字那一格按 Enter 也是送出
    by('FormDataNote').addEventListener('submit', (event) => { event.preventDefault(); text.Send(); });
    text.addEventListener('send', async () => {
        text.busy = true;
        const spot = at.point || { page: at.page, screen: at.screen, spot: '', x: '', y: '' };
        const back = await Send('write', { type: at.mode.type, id: at.mode.id, v: at.v, who: who.value.trim(), text: text.value.trim(), page: spot.page, screen: spot.screen, spot: spot.spot, x: spot.x, y: spot.y }, text.files);
        text.busy = false;
        if (back.kind !== 'success') { say.textContent = back.message; return; }
        if (!staff) localStorage.setItem('design-who', who.value.trim());
        const { type, id } = at.mode;
        Clear();
        await Fresh();
        // 換到寫好的那一則在的那一邊：新寫的在「還沒改好」，客戶回覆過的也回到「還沒改好」
        const one = type === 'new' ? [...notes.querySelectorAll('.ds-note')].pop() : notes.querySelector('[data-id="' + id + '"]').closest('.ds-note');
        if (one.dataset.state !== notes.dataset.show) by(one.dataset.state === 'done' ? 'dsDone' : 'dsOpen').click();
        one.scrollIntoView({ block: type === 'new' ? 'end' : 'nearest' });
    });

    // 留言上的按鈕
    let undo = 0;
    const Act = async (name, values) => {
        const back = await Send(name, values);
        say.textContent = back.kind === 'success' ? '' : back.message;
        await Fresh();
        return back.kind === 'success';
    };
    notes.addEventListener('click', async (event) => {
        const button = event.target.closest('[data-do]');
        if (!button) return;
        const note = button.closest('.ds-note');
        const one = button.closest('[data-id]');
        const words = one.querySelector('[data-role="text"]').textContent;
        await ({
            go: () => { Mark(note.dataset.id); Shut('dsTalk'); },
            reply: () => Mode('reply', note.dataset.id, note.dataset.no, ''),
            edit: () => Mode('edit', one.dataset.id, note.dataset.no, words),
            done: () => Act('done', { id: note.dataset.id, on: 1 }),
            undone: () => Act('done', { id: note.dataset.id, on: 0 }),
            drop: async () => {
                if (!await Act('drop', { id: one.dataset.id })) return;
                by('dsUndoText').textContent = one === note ? '已刪除留言 ' + note.dataset.no : '已刪除回覆';
                by('dsUndo').hidden = false;
                by('dsUndoGo').onclick = () => { by('dsUndo').hidden = true; Act('back', { id: one.dataset.id }); };
                clearTimeout(undo);
                undo = setTimeout(() => { by('dsUndo').hidden = true; }, 10000);
            }
        })[button.dataset.do]();
    });

    // ── 確認 ────────────────────
    const dialog = by('dsAgree');
    topBar.addEventListener('click', async (event) => {
        const version = event.target.closest('[data-v]');
        if (version && version.dataset.v !== at.v) { at.v = version.dataset.v; Version(); Load(); }
        const button = event.target.closest('[data-do]');
        if (!button) return;
        if (button.dataset.do === 'unagree') { await Act('agree', { on: 0, v: at.v }); return; }
        await Fresh();
        const left = notes.querySelector('[data-open]').dataset.open;
        const { unseen } = topBar.querySelector('[data-now]').dataset;
        by('dsAgreeUnseen').textContent = '還沒看過：' + unseen;
        by('dsAgreeUnseen').hidden = unseen === '';
        by('dsAgreeTitle').textContent = '確認第 ' + at.v + ' 版';
        by('dsAgreeLeft').textContent = left === '0' ? '' : '還有 ' + left + ' 則留言沒改好。';
        by('dsAgreeWho').value = who.value;
        by('dsAgreeSay').textContent = '';
        window.bootstrap.Modal.getOrCreateInstance(dialog).show();
    });
    by('FormDataAgree').addEventListener('submit', async (event) => {
        event.preventDefault();
        const name = by('dsAgreeWho').value.trim();
        const form = event.target;
        window.Sending(form, true, event.submitter);
        const back = await Send('agree', { on: 1, v: at.v, who: name }).finally(() => window.Sending(form, false));
        if (back.kind !== 'success') { by('dsAgreeSay').textContent = back.message; return; }
        who.value = name;
        localStorage.setItem('design-who', name);
        window.bootstrap.Modal.getOrCreateInstance(dialog).hide();
        await Fresh();
    });

    // 一打開就跟站台要；之後每 5 秒要一次，沒有在看時不要，回來看的時候馬上要一次。連不上時寫出來，連上了就拿掉
    let asking = false;
    const Beat = async () => {
        if (asking) return;
        asking = true;
        const fine = await Fresh();
        if (!fine) say.textContent = page.dataset.lost; else if (say.textContent === page.dataset.lost) say.textContent = '';
        asking = false;
    };
    Icons();
    To();
    Beat();
    setInterval(() => { if (!document.hidden) Beat(); }, 5000);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) Beat(); });
})();
