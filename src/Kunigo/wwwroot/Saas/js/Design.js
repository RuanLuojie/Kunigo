'use strict';

// 樣品確認的畫面：客戶、公司的人看樣品、換版本、寫留言、確認；客戶也在這裡看報價單、送出申請
(function () {
    const page = document.getElementById('design');
    // 找元素：用 id 拿到這一頁的元素
    const by = (id) => document.getElementById(id);
    const frame = by('dsFrame');
    const notes = by('dsNotes');
    const topBar = by('dsTop');
    const text = by('dsBox');
    const who = by('dsWho');
    const say = by('dsSay');
    const token = page.querySelector('input[name="__RequestVerificationToken"]').value;

    // 記在瀏覽器的值：這台瀏覽器的代號、填過的名字，下次打開還在
    const Kept = (key, first) => { const value = localStorage.getItem(key) || first; localStorage.setItem(key, value); return value; };
    const me = Kept('design-me', [...crypto.getRandomValues(new Uint8Array(16))].map((one) => one.toString(16).padStart(2, '0')).join(''));
    who.value = localStorage.getItem('design-who') || who.value;

    const at = { v: page.dataset.at, page: '', screen: '', pages: [], screens: [], changed: [], mode: { type: 'new', id: 0, name: '' }, point: null, ready: false, shown: '', go: '', full: false, wide: '' };

    // 站台的網址：帶上誰在看哪一個案件的網址
    const Url = (name, more) => page.dataset[name] + '?' + new URLSearchParams({ key: page.dataset.key, me, ...more });
    // 跟站台拿：拿回畫好的一段，拿不到是 undefined
    const Get = (url) => fetch(url, { cache: 'no-store' }).then(window.Heard, window.Heard).then((back) => (back.ok && !back.redirected ? back.text() : undefined)).catch(() => undefined);
    // 送一件事：把留言、確認這類動作送到站台，拿回成不成和原因
    const Send = (name, values, files) => {
        const sent = new FormData();
        Object.entries({ __RequestVerificationToken: token, key: page.dataset.key, guest: me, ...values }).forEach(([key, value]) => sent.append(key, value));
        (files || []).forEach((file) => sent.append('file', file));
        return fetch(page.dataset[name], { method: 'POST', body: sent }).then(window.Heard, window.Heard).then((back) => (back.ok && !back.redirected ? back.json() : Promise.reject(back)))
            .catch(() => ({ kind: 'error', message: window.Lost() }));
    };
    // 告訴樣品：把要做的事傳給中間那一格的樣品
    const Tell = (message) => { if (at.ready) frame.contentWindow.postMessage({ design: message }, '*'); };
    // 畫圖示：把新放上的圖示畫出來
    const Icons = () => window.lucide.createIcons();

    // 選到的版本：版本選單裡現在看的那一版
    const Picked = () => topBar.querySelector('[data-v="' + at.v + '"]');
    // 標出版本：版本選單標出現在看的那一版，不是最新的不能確認
    const Version = () => {
        topBar.querySelectorAll('[data-v]').forEach((one) => one.classList.toggle('active', one.dataset.v === at.v));
        topBar.querySelector('[data-role="version"]').textContent = '第 ' + at.v + ' 版';
        const old = at.v !== topBar.querySelector('[data-now]').dataset.now;
        topBar.querySelectorAll('[data-do="agree"]').forEach((one) => { one.disabled = old; one.title = old ? '換到最新的一版才能確認' : ''; });
    };
    let topHtml = '';
    // 換上版本和確認：跟站台拿最上面那一列的右半，有變才換
    const Top = async () => {
        const html = await Get(Url('top'));
        if (html === undefined) return false;
        if (html === topHtml || topBar.querySelector('.show')) return true;
        const before = topBar.querySelector('[data-now]');
        const latest = before && before.dataset.now === at.v;
        topHtml = html;
        if (!html.includes('data-now')) { window.location.reload(); return true; }
        topBar.innerHTML = html;
        Icons();
        by('dsAgreed').textContent = topBar.querySelector('[data-agreed]').textContent;
        by('dsAgreed').hidden = by('dsAgreed').textContent === '';
        const now = topBar.querySelector('[data-now]').dataset.now;
        if (!Picked() || (latest && now !== at.v)) at.v = now;
        Version();
        if (at.v !== at.shown) Load();
        return true;
    };

    // 樣品的網址：一版樣品裡一個檔的網址
    const Site = (v, file) => [page.dataset.site, v, ...file.split('/').map(encodeURIComponent)].join('/') + '?page';
    // 打開一項：網頁、圖片放進中間那一格，不多記一筆「上一頁」；其他的檔寫檔名和「下載」，網址寫網址和「打開」
    const Open = (file, screen) => {
        const one = at.pages.find((two) => two.file === file) || at.pages[0];
        const shown = one.kind === 'page';
        const href = one.kind === 'link' ? one.href : page.dataset.file + '/' + one.href + '?' + new URLSearchParams({ key: page.dataset.key });
        if (!shown) Full(false);
        frame.hidden = !shown;
        by('dsCard').hidden = shown;
        by('dsCardName').textContent = one.name;
        by('dsCardOpen').hidden = one.kind !== 'link';
        by('dsCardDown').hidden = one.kind !== 'file';
        [by('dsCardOpen'), by('dsCardDown')].forEach((two) => { two.href = href; });
        by('dsCardDown').download = one.name;
        ['dsPoint', 'dsAgain', 'dsWide'].forEach((id) => { by(id).disabled = !shown; });
        Object.assign(at, { page: one.file, screen, ready: false, screens: [], changed: [] });
        frame.contentWindow.location.replace(Site(at.v, one.file));
    };
    // 打開一版：左邊換成這一版的每一頁、每一個檔和網址，還在同一頁
    const Load = () => {
        if (by('dsMain').hidden) return;
        at.shown = at.v;
        at.pages = JSON.parse(Picked().dataset.pages);
        find.disabled = false;
        Open(at.page, at.pages.some((one) => one.file === at.page) ? at.screen : '');
        List();
        To();
        Stop();
    };
    // 跟上一版比：標出這一頁有哪幾張跟上一版不一樣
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
        // 收到上一版的特徵：拿上一版每一張的特徵跟這一版比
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
    // 換到一張畫面：讓中間那一格顯示某一頁的某一張
    const Screen = (file, name) => {
        if (file === at.page && at.ready) { at.screen = name; Tell({ do: 'show', screen: name }); } else Open(file, name);
        List();
        const active = by('dsScreens').querySelector('.active');
        if (active) active.scrollIntoView({ block: 'nearest' });
        To();
    };
    // 左邊清單的列：每一頁，和正在看的那一頁的每一張
    const Rows = () => {
        const inner = at.screens.filter((one) => one !== '').map((screen) => ({ page: at.page, screen, name: screen }));
        if (at.pages.length < 2) return [{ page: at.page, screen: '', name: '全部', mark: '' }, ...inner];
        return at.pages.flatMap((one) => [{ page: one.file, screen: '', name: one.name, mark: one.mark }, ...(one.file === at.page ? inner.map((two) => ({ ...two, deep: true })) : [])]);
    };
    // 位置的名稱：寫成「頁名，畫面名」讓留言看得出寫在哪裡
    const Place = (file, screen) => {
        const name = at.pages.length > 1 ? (at.pages.find((one) => one.file === file) || { name: '' }).name : '';
        return [name, screen].filter((one) => one !== '').join('，');
    };
    // 分出組名：把「管理 › 人員」拆成組名和名稱，清單照組排
    const Split = (row) => { const cut = row.deep ? -1 : row.name.indexOf(' › '); return cut < 0 ? ['', row.name] : [row.name.slice(0, cut), row.name.slice(cut + 3)]; };
    const find = by('dsFind');
    // 畫左邊清單：每一頁、每一張，和跟上一版比、幾則待修改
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
            // 找格子：一列裡某一格的元素
            const role = (key) => items[index].querySelector('[data-role="' + key + '"]');
            const changed = at.changed.find((one) => one.screen === row.screen && one.screen !== '' && row.page === at.page);
            role('mark').textContent = changed ? changed.mark : row.mark || '';
            role('num').textContent = String(open.filter((one) => one.page === row.page && (row.screen === '' || one.screen === row.screen)).length || '');
            items[index].classList.toggle('active', row.page === at.page && row.screen === at.screen);
            items[index].hidden = !row.name.toLowerCase().includes(find.value.trim().toLowerCase());
        });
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
    // 送號碼：把這一頁有指位置的留言交給樣品畫號碼
    const Pins = () => Tell({ do: 'pins', rows: at.full ? [] : [...notes.querySelectorAll('.ds-note')].filter((one) => one.dataset.page === at.page && one.dataset.x !== '' && one.dataset.state === notes.dataset.show)
        .map((one) => ({ id: one.dataset.id, no: one.dataset.no, screen: one.dataset.screen, spot: one.dataset.spot, x: Number(one.dataset.x), y: Number(one.dataset.y), done: one.dataset.state === 'done' }))
        .concat(at.point && at.point.page === at.page ? [{ id: 'new', no: '+', screen: at.point.screen, spot: at.point.spot, x: at.point.x, y: at.point.y, done: false }] : []) });

    // 收起兩邊：寬螢幕時左右兩邊收起、打開，下次打開一樣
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

    // 全螢幕：只留中間的樣品佔滿整個視窗，離開後回到原本的寬度和兩邊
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

    // 關上一邊：窄螢幕時把蓋上來的左邊或右邊關掉
    const Shut = (id) => { const pane = window.bootstrap.Offcanvas.getInstance(by(id)); if (pane) pane.hide(); };
    // 打開一邊：窄螢幕時打開蓋上來的那一邊，寬螢幕時打開收著的
    const Pull = (id) => { if (getComputedStyle(by(id)).position === 'fixed') window.bootstrap.Offcanvas.getOrCreateInstance(by(id)).show(); else Fold(id, false); };

    // 停止指位置：收起提示，告訴樣品不用再指
    const Stop = () => { by('dsPointing').hidden = true; Tell({ do: 'point', on: false }); };
    window.addEventListener('message', (event) => {
        if (event.source !== frame.contentWindow || !event.data || !event.data.design) return;
        const got = event.data.design;
        ({
            ready: () => {
                at.ready = true;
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
            stay: () => window.Stay?.(),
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

    let notesHtml = '';
    // 換上留言：跟站台拿每一則留言，有變才換，選著的那一則還選著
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
    const quote = by('dsQuote');
    const views = [...document.querySelectorAll('[name="dsView"]')];
    const typed = {};
    let quoteHtml = '';
    // 換上報價單：跟站台拿給客戶的那一張，有變才換，填到一半的同一格留著；在看樣品時換了新的，分頁上寫「新的」
    const Quote = async () => {
        if (views.length === 0) return true;
        const html = await Get(Url('quote'));
        if (html === undefined) return false;
        if (html === quoteHtml) return true;
        if (!html.includes('data-sheet')) { window.location.reload(); return true; }
        by('dsNew').textContent = quoteHtml !== '' && quote.hidden ? ' 新的' : '';
        quoteHtml = html;
        quote.innerHTML = html;
        quote.querySelectorAll('[data-ask]').forEach((one) => { one.value = typed[one.dataset.ask] || ''; });
        Icons();
        return true;
    };
    views.forEach((one) => one.addEventListener('change', () => {
        const sample = one.value === 'sample';
        quote.hidden = sample;
        by('dsMain').hidden = !sample;
        topBar.hidden = !sample;
        if (!sample) { by('dsNew').textContent = ''; return; }
        if (Picked() && at.v !== at.shown) Load();
    }));
    // 寫原因：沒填好的那一格標紅框，下面寫要填什麼
    const Fault = (input, words) => {
        input.classList.toggle('is-invalid', words !== '');
        input.setAttribute('aria-invalid', String(words !== ''));
        input.nextElementSibling.textContent = words;
    };
    quote.addEventListener('input', (event) => {
        typed[event.target.dataset.ask] = event.target.value;
        Fault(event.target, '');
        by('dsApplySay').textContent = '';
        by('FormDataApply').dataset.step = 'fill';
    });
    quote.addEventListener('click', (event) => {
        if (!event.target.closest('#dsApplyBack')) return;
        by('FormDataApply').dataset.step = 'fill';
        by('FormDataApply').querySelector('[type="submit"]').focus();
    });
    quote.addEventListener('submit', async (event) => {
        event.preventDefault();
        const form = event.target;
        const asks = [...form.querySelectorAll('[data-ask]')];
        asks.forEach((one) => Fault(one, one.value.trim() === '' ? one.dataset.need : ''));
        const empty = asks.find((one) => one.value.trim() === '');
        if (empty) { form.dataset.step = 'fill'; empty.focus(); return; }
        if (form.dataset.step === 'fill') { by('dsApplySay').textContent = ''; form.dataset.step = 'sure'; by('dsApplyBack').focus({ focusVisible: false }); return; }
        window.Sending(form, true, event.submitter);
        const answers = Object.fromEntries(asks.map((one) => [one.dataset.ask, one.value.trim()]));
        const back = await fetch(page.dataset.apply, { method: 'POST', headers: { 'Content-Type': 'application/json', RequestVerificationToken: token }, body: JSON.stringify({ key: page.dataset.key, parent_id: form.closest('[data-sheet]').dataset.sheet, answers: JSON.stringify(answers) }) })
            .then(window.Heard, window.Heard).then((got) => (got.ok && !got.redirected ? got.json() : Promise.reject(got))).catch(() => ({ kind: 'error', message: window.Lost() }));
        window.Sending(form, false);
        form.dataset.step = 'fill';
        const faults = back.faults || [];
        asks.forEach((one) => Fault(one, faults.filter((two) => two.field === one.dataset.ask).map((two) => two.message).join('；')));
        if (faults.length > 0) { asks.find((one) => one.classList.contains('is-invalid'))?.focus(); return; }
        const held = quoteHtml;
        await Fresh();
        const say = by(quoteHtml === held ? 'dsApplySay' : 'dsQuoteSay');
        if (back.kind !== 'success') { say.hidden = false; (say.querySelector('span') || say).textContent = back.message; }
        if (quoteHtml !== held) { quote.scrollTop = back.kind === 'success' ? by('dsOrder').getBoundingClientRect().top - quote.getBoundingClientRect().top + quote.scrollTop - 16 : 0; quote.focus({ preventScroll: true }); }
    });

    // 重新整理：換上報價單，換上版本和確認，再換上留言
    const Fresh = async () => (await Quote()) && (await Top()) && Notes();
    // 選一則留言：那一則亮起來，中間換到那一張、捲到它的號碼
    const Mark = (id) => {
        notes.querySelectorAll('.ds-note').forEach((one) => one.classList.toggle('active', one.dataset.id === id));
        const one = notes.querySelector('.ds-note.active');
        one.scrollIntoView({ block: 'nearest' });
        const { page: file, screen, made } = one.dataset;
        const has = at.pages.some((two) => two.file === file);
        if (has && file !== at.page) { at.go = id; Screen(file, screen); return; }
        if (has && screen !== at.screen && (screen === '' || at.screens.includes(screen))) Screen(file, screen);
        Tell({ do: 'go', id });
        if ((!has || (screen !== '' && !at.screens.includes(screen))) && made !== at.v && topBar.querySelector('[data-v="' + made + '"]')) {
            Object.assign(at, { v: made, page: file, screen, go: id });
            Version();
            Load();
        }
    };
    document.querySelectorAll('[name="dsShow"]').forEach((one) => one.addEventListener('change', () => { notes.dataset.show = one.value; Pins(); }));

    // 正在做什麼：打字框上面那一行寫正在回覆、修改哪一則，指出位置了沒
    const To = () => {
        const { type, name } = at.mode;
        by('dsTo').textContent = type === 'reply' ? '回覆 ' + name : type === 'edit' ? '修改 ' + name : '已指出位置';
        by('dsToRow').hidden = type === 'new' && !at.point;
        by('dsPoint').hidden = type !== 'new';
        text.toggleAttribute('files', type !== 'edit');
        text.toggleAttribute('save', type === 'edit');
        text.setAttribute('send', type === 'edit' ? '儲存' : '送出');
    };
    const drafts = [];
    // 換打字框：打字框換成一則留言寫到一半的樣子
    const Turn = ({ mode, point, files, words }) => {
        Object.assign(at, { mode, point });
        text.Clear();
        text.value = words;
        text.files = files;
        say.textContent = '';
        Pins();
        To();
    };
    // 回到上一則：這一則送出、取消之後，打字框回到之前寫到一半的那一則
    const Clear = () => Turn(drafts.pop() || { mode: { type: 'new', id: 0, name: '' }, point: null, files: [], words: '' });
    // 換成回覆、修改：打字框改成回覆或修改某一則，寫到一半的那一則先留著
    const Mode = (type, id, name, words) => {
        const Same = ({ mode }) => mode.type === type && mode.id === id;
        if (!Same(at)) {
            if (at.mode.type === 'new' || text.files.length > 0 || text.value !== at.mode.first) drafts.push({ mode: at.mode, point: at.point, files: text.files, words: text.value });
            const place = drafts.findIndex(Same);
            Turn(place < 0 ? { mode: { type, id, name, first: words }, point: null, files: [], words } : drafts.splice(place, 1)[0]);
        }
        text.focus();
    };
    by('dsToClear').addEventListener('click', () => { if (at.mode.type === 'new') { at.point = null; Pins(); To(); } else Clear(); });
    text.addEventListener('input', () => { say.textContent = ''; });
    by('dsPoint').addEventListener('click', () => {
        Shut('dsTalk');
        by('dsPointing').hidden = false;
        Tell({ do: 'point', on: true });
    });
    by('dsPointStop').addEventListener('click', () => { Stop(); Pull('dsTalk'); });

    by('FormDataNote').addEventListener('submit', (event) => { event.preventDefault(); text.Send(); });
    text.addEventListener('send', async () => {
        text.busy = true;
        const spot = at.point || { page: at.page, screen: at.screen, spot: '', x: '', y: '' };
        const back = await Send({ new: 'note', reply: 'reply', edit: 'edit' }[at.mode.type], { parent_id: at.mode.id, version: at.v, name: who.value.trim(), body: text.value.trim(), page: spot.page, screen: spot.screen, spot: spot.spot, x: spot.x, y: spot.y }, text.files);
        text.busy = false;
        if (back.kind !== 'success') { say.textContent = back.message; return; }
        localStorage.setItem('design-who', who.value.trim());
        const { type, id } = at.mode;
        Clear();
        await Fresh();
        const one = type === 'new' ? [...notes.querySelectorAll('.ds-note')].pop() : notes.querySelector('[data-id="' + id + '"]').closest('.ds-note');
        if (one.dataset.state !== notes.dataset.show) by(one.dataset.state === 'done' ? 'dsDone' : 'dsOpen').click();
        one.scrollIntoView({ block: type === 'new' ? 'end' : 'nearest' });
    });

    let undo = 0;
    // 做一件事：送出一個動作，不成寫原因，再重新整理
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
            done: () => Act('done', { parent_id: note.dataset.id }),
            undone: () => Act('undone', { parent_id: note.dataset.id }),
            drop: async () => {
                if (!await Act('drop', { parent_id: one.dataset.id })) return;
                by('dsUndoText').textContent = one === note ? '已刪除留言 ' + note.dataset.no : '已刪除回覆';
                by('dsUndo').hidden = false;
                by('dsUndoGo').onclick = () => { by('dsUndo').hidden = true; Act('back', { parent_id: one.dataset.id }); };
                clearTimeout(undo);
                undo = setTimeout(() => { by('dsUndo').hidden = true; }, Number(document.body.dataset.undo) * 1000);
            }
        })[button.dataset.do]();
    });

    const dialog = by('dsAgree');
    topBar.addEventListener('click', async (event) => {
        const version = event.target.closest('[data-v]');
        if (version && version.dataset.v !== at.v) { at.v = version.dataset.v; Version(); Load(); }
        const button = event.target.closest('[data-do]');
        if (!button) return;
        if (button.dataset.do === 'unagree') { await Act('cancel', {}); return; }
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
        const back = await Send('agree', { version: at.v, name }).finally(() => window.Sending(form, false));
        if (back.kind !== 'success') { by('dsAgreeSay').textContent = back.message; return; }
        who.value = name;
        localStorage.setItem('design-who', name);
        window.bootstrap.Modal.getOrCreateInstance(dialog).hide();
        await Fresh();
    });

    let asking = false;
    let lost = null;
    // 定時重新整理：每隔一段時間拿最新的，連不上時寫出來
    const Beat = async () => {
        if (asking) return;
        asking = true;
        const fine = await Fresh();
        if (!fine) lost = window.Lost();
        if (!fine) say.textContent = lost; else if (say.textContent === lost) say.textContent = '';
        asking = false;
    };
    Icons();
    To();
    Beat();
    setInterval(() => { if (!document.hidden) Beat(); }, 5000);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) Beat(); });
})();
