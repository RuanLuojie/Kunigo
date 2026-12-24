'use strict';

// WebMail：讓公司人員在站台上收、寄自己公司信箱的信
(function () {
    // 找一個元件：照選擇器找第一個
    const One = (selector, root) => (root || document).querySelector(selector);
    // 找元件：照選擇器找全部
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const box = One('#wmBox');
    const side = One('#wmSide');
    const rows = One('#wmRows');
    const read = One('#wmRead');
    const letter = One('#wmLetter');
    const write = One('#wmWrite');
    const settings = One('#wmSettings');
    const said = One('#wmSaid');
    const query = One('#wmQuery');
    const find = One('#wmFind');
    const open = One('#wmOpen');
    const fresh = One('#wmNew');
    const token = One('#wmDo');
    const picked = new Set();
    const turns = new WeakMap();
    let typing = 0;
    let saving = 0;
    let line = Promise.resolve();
    let fading = 0;

    // 接動作：root 裡對得上選擇器的那一個被按、被改時做事
    const On = (root, type, selector, act) => root.addEventListener(type, (event) => {
        const one = event.target.closest(selector);
        if (one) act(one, event);
    });

    // 站台回的話：寫在框的下緣讓公司人員看到，5 秒後收起來
    function Say(text) {
        clearTimeout(fading);
        said.textContent = text;
        said.hidden = false;
        fading = setTimeout(() => { said.hidden = true; }, 5000);
    }

    // 跟站台要、送：連不上是沒要到
    async function Ask(url, body) {
        const back = await window.Ask(url, body && { method: 'POST', body });
        if (!back) throw new Error(window.Lost());
        return back;
    }

    // 一件事的結果：站台回的那一個，連不上是沒做成
    const Reply = (url, body) => Ask(url, body).then((back) => back.json()).catch(() => ({ kind: 'error', message: window.Lost() }));

    // 一段畫面：站台畫好的，連不上寫出來、回 null
    const Page = (url, body) => Ask(url, body).then((back) => back.text()).catch(() => { Say(window.Lost()); return null; });

    // 要送的值：每一格的名稱和值，加上站台認得這個人的那一格
    function Body(values) {
        const body = new FormData(token);
        for (const [name, value] of values) body.append(name, value);
        return body;
    }

    // 送一件事：把要送的值（名稱和值一對一對）送給站台，做不了的原因寫出來，做成了回 true
    async function Post(url, values) {
        const answer = await Reply(url, Body(values));
        const done = answer.kind === 'success';
        if (!done) Say(answer.message);
        return done;
    }

    // 焦點：移到一個看得到的元件上，用鍵盤的人知道自己在哪
    function Land(target) {
        if (target?.offsetParent) target.focus();
    }

    // 換一段畫面：把站台畫好的放進容器，焦點放回原本那一個；busy 說正在用時不換
    async function Put(target, url, body, busy) {
        const turn = (turns.get(target) || 0) + 1;
        turns.set(target, turn);

        const html = await Page(url, body);
        if (html === null || turns.get(target) !== turn || busy?.()) return false;

        const held = target.contains(document.activeElement) ? document.activeElement.id : '';
        target.innerHTML = html;
        window.lucide.createIcons();
        Land(document.getElementById(held));
        return true;
    }

    // 正在看的編號：右邊正在寫的草稿或正在看的那一封，都沒有是空字串
    const At = () => One('[name="id"]', write)?.value ?? One('[data-state]', letter).dataset.id;

    // 清單的條件：信件匣、搜尋、篩選、排序、右邊正在看哪一封
    const Terms = (more) => new URLSearchParams({ ...Object.fromEntries(new FormData(query)), at: At(), ...more });

    // 右邊那一欄：換成看信或寫信，窄螢幕決定右邊開不開
    function Show(which, opened) {
        letter.hidden = which !== 'letter';
        write.hidden = which !== 'write';
        box.toggleAttribute('data-open', opened);
    }

    // 設定：開著時清單和讀信兩欄換成設定
    const Setting = (on) => box.toggleAttribute('data-set', on);

    // 規則那一塊：重新要，open 是 new、要編輯那一條的編號，空字串是收起表單
    const Rules = (open) => Put(One('#wmRules', settings), box.dataset.rules + '?' + new URLSearchParams({ open }));

    // 收起規則表單：焦點回到「編輯」或「新增規則」
    const Back = (id) => Land(One('#wmRuleEdit-' + id, settings) || One('#wmRuleOpen', settings));

    // 排序鈕的字：寫排序欄位和現在的方向
    function Labels() {
        const sort = One('#wmSort').value;
        const turn = One('#wmTurn');
        One('#wmBy span').textContent = '依' + One('[data-sort="' + sort + '"]', query).textContent;
        turn.textContent = turn.dataset[sort].split(',')[One('#wmDesc').value];
    }

    // 收起來的資料夾：從 localStorage 讀編號
    const Shut = () => (localStorage.getItem('wmShut') || '').split(' ').filter(Boolean);
    // 記下收起來的資料夾：存進 localStorage，下次打開還收著
    const Keep = (ids) => localStorage.setItem('wmShut', [...new Set(ids)].join(' '));

    // 搜尋範圍：換成所有信件匣或目前信件匣，按鈕、選單、提示字跟著寫
    function Scope(scope) {
        One('#wmScope').value = scope;
        All('[data-scope]', query).forEach((one) => {
            one.classList.toggle('active', one.dataset.scope === scope);
            one.setAttribute('aria-current', String(one.dataset.scope === scope));
        });
        One('#wmWhere span').textContent = One('[data-scope="' + scope + '"]', query).textContent;
        find.placeholder = '搜尋 ' + (scope === 'all' ? '所有信件匣' : find.dataset.name);
    }

    // 窄螢幕的信件匣：展開著的重新要之後也展開著
    function Unfold(open) {
        One('#wmPicks', side).classList.toggle('show', open);
        One('[data-bs-target="#wmPicks"]', side).setAttribute('aria-expanded', String(open));
    }

    // 現在看的信件匣：清單的條件、對方叫什麼、提示字跟著它
    function Stand(one) {
        One('#wmAt').value = one.dataset.box;
        One('#wmWho').textContent = one.dataset.who;
        find.dataset.name = one.dataset.name;
        Scope(One('#wmScope').value);
        Labels();
    }

    // 左邊那一欄正在用：資料夾名稱打到一半、游標在子資料夾的輸入框，或「⋯」選單開著
    const Busy = () => All('[name="subject"]', side).some((one) => one.value) || One('.wm-sub:not([hidden]) :focus, .dropdown-menu.show', side) !== null;

    // 信件匣：重新要左邊那一欄，正在用就不換
    async function Boxes() {
        const open = One('#wmPicks.show', side) !== null;
        if (!await Put(side, side.dataset.swap + '?' + new URLSearchParams({ box: One('#wmAt').value, shut: Shut().join(' ') }), undefined, Busy)) return;

        Unfold(open);
        All('[data-count="WebMail"]').forEach((one) => { one.textContent = One('#wm-box-inbox .wm-count', side).textContent; });
        Stand(One('.wm-pick.active[data-box]', side));
    }

    // 勾選：清單上的勾照勾著的那幾封畫，離開清單的不算；有勾時「全部」「未讀取」那一列換成已選幾封和能一次做的事
    function Ticks() {
        const ticks = All('.wm-tick', rows);
        const on = ticks.filter((one) => picked.has(one.value));
        picked.clear();
        on.forEach((one) => picked.add(one.value));
        ticks.forEach((one) => { one.checked = picked.has(one.value); });

        const lost = Lost().length;
        One('#wmMany').hidden = on.length === 0;
        One('#wmOnly').hidden = on.length > 0;
        One('#wmCount').textContent = '已選 ' + on.length + ' 封';
        One('#wmDrop').hidden = lost > 0;
        One('#wmLose').hidden = lost === 0;
        One('#wmLost').textContent = lost === on.length ? '永久刪除，不能復原' : '其中 ' + lost + ' 封永久刪除，不能復原';
        One('#wmMove').disabled = on.some((one) => one.dataset.type === 'draft');
        One('#wmSeen').disabled = Unread().length === 0;
    }

    // 已選信件裡，再刪就沒有的：草稿和刪除的郵件裡的
    const Lost = () => All('.wm-tick', rows).filter((one) => picked.has(one.value) && (one.dataset.type === 'draft' || one.dataset.box === 'deleted')).map((one) => one.value);
    // 已選信件裡，還沒看過的
    const Unread = () => All('.wm-item[data-state="unread"]', rows).filter((one) => picked.has(one.value)).map((one) => one.value);

    // 換條件：勾的都拿掉，清單從第一段重新要
    function Seek() {
        picked.clear();
        Ticks();
        return List();
    }

    const eye = new IntersectionObserver((seen) => seen.filter((one) => one.isIntersecting).forEach((one) => More(one.target)), { root: rows });
    // 看到最下面：清單捲到最後一列時拿下一段
    const Watch = () => All('#wmMore:not([hidden])', rows).forEach((one) => eye.observe(one));

    // 下一段：跟站台要下一段信接在清單後面，連不上的 5 秒後再試
    async function More(more) {
        eye.unobserve(more);
        const html = await Page(query.action + '?' + Terms({ skip: more.dataset.skip, part: more.dataset.part }));
        if (!more.isConnected) return;

        if (html === null) {
            setTimeout(() => eye.observe(more), 5000);
            return;
        }

        more.outerHTML = html;
        window.lucide.createIcons();
        Watch();
    }

    // 清單：從第一段重新要
    const List = () => Put(rows, query.action + '?' + Terms()).then(() => { Ticks(); Watch(); });

    // 重新要：信件匣和清單一起，往下捲著時看的那一封留在原位
    async function Fresh() {
        await Boxes();
        const count = All('.wm-item', rows).length;
        const seen = rows.scrollTop > 0 ? All('.wm-item', rows).find((one) => one.getBoundingClientRect().bottom > rows.getBoundingClientRect().top) : undefined;
        const from = seen?.getBoundingClientRect().top;
        await Put(rows, query.action + '?' + Terms({ take: count }));
        const same = seen && document.getElementById(seen.id);
        if (same) rows.scrollTop += same.getBoundingClientRect().top - from;
        Ticks();
        Watch();
    }

    // 離開寫信：改過還沒存的存成草稿，表單收掉
    async function Leave() {
        const form = One('form[data-dirty]', write);
        if (form) Save(form);
        clearTimeout(saving);
        write.innerHTML = '';
        await line;
    }

    // 看一封信：右邊換成它，清單上那一封亮著；stay 是 1 時不算看過
    async function See(id, stay) {
        await Leave();
        await Put(letter, open.action, Body([['id', id], ['stay', stay]]));

        const shown = One('[data-state]', letter).dataset;
        All('.wm-item', rows).forEach((one) => {
            const on = one.value === shown.id;
            one.classList.toggle('active', on);
            one.setAttribute('aria-current', String(on));
            if (!on) return;
            one.dataset.state = shown.state;
            one.setAttribute('aria-label', (shown.state === 'unread' ? '未讀，' : '') + one.dataset.about);
        });
        Show('letter', shown.id !== '');
    }

    // 存一次草稿：送那一刻表單上的字，沒存成的留著等下一次；第一次存回的編號放進表單，信件匣的數字、附件換成這份草稿的
    async function Stash(form) {
        const id = One('[name="id"]', form);
        const born = id.value === '';
        delete form.dataset.dirty;

        const answer = await Reply(box.dataset.save, new FormData(form));
        One('#wmSaved', form).textContent = answer.message;
        if (answer.kind !== 'success') {
            form.dataset.dirty = '1';
            return;
        }

        id.value = answer.id;
        One('[name="skip"]', form).value = '';
        List();
        if (born) {
            Boxes();
            await Files(form);
        }
    }

    // 存草稿：排在前一次後面送，不會開出兩份
    function Save(form) {
        clearTimeout(saving);
        line = line.then(() => Stash(form));
        return line;
    }

    // 附件列：重新要這份草稿的附件
    const Files = (form) => Put(One('#wmFiles', form), box.dataset.files + '?' + new URLSearchParams({ id: One('[name="id"]', form).value }));

    On(side, 'click', '[data-box]:not([data-do])', async (one) => {
        All('.wm-pick[data-box]', side).forEach((each) => each.classList.toggle('active', each === one));
        picked.clear();
        Ticks();
        find.value = '';
        One('#wmScope').value = '';
        Stand(one);
        Setting(false);
        Unfold(false);
        await See('', '');
        Fresh();
    });

    On(side, 'click', '[data-twist]', async (one) => {
        const id = one.dataset.twist;
        const others = Shut().filter((each) => each !== id);
        Keep(one.getAttribute('aria-expanded') === 'true' ? [...others, id] : others);
        await Boxes();
        Land(One('[data-twist="' + id + '"]', side));
    });

    On(side, 'click', '[data-sub]', (one) => {
        All('.wm-sub', side).forEach((form) => { form.hidden = form.dataset.under !== one.dataset.sub; });
        setTimeout(() => Land(document.getElementById('wm-sub-' + one.dataset.sub)), 0);
    });

    On(side, 'keydown', '.wm-sub', (form, event) => {
        if (event.key !== 'Escape') return;
        form.reset();
        form.hidden = true;
        Land(document.getElementById('wm-more-' + form.dataset.under));
    });

    On(side, 'click', '[data-rename]', (one) => {
        One('#wmFolder [name="id"]').value = one.dataset.rename;
        One('#wmFolderName').value = one.dataset.name;
        Land(One('#wmFolderName'));
    });

    side.addEventListener('submit', async (event) => {
        event.preventDefault();
        const form = event.target;
        const under = form.dataset.under;

        window.Sending(form, true, event.submitter);
        const answer = await Reply(box.dataset.folder, Body(new FormData(form)));
        window.Sending(form, false);

        if (answer.kind !== 'success') {
            One('.wm-says', form).textContent = answer.message;
            return;
        }

        Keep(Shut().filter((one) => one !== under));
        form.reset();
        form.hidden = under !== undefined;
        All('#wmFolder [name="id"]', side).forEach((one) => { one.value = ''; });
        await Fresh();
        Land(document.getElementById('wm-box-' + under));
        if (box.hasAttribute('data-set')) Rules('');
    });
    On(side, 'input', 'form', (form) => { One('.wm-says', form).textContent = ''; });

    // 篩選：按鈕和選單寫選的那一項，沒選寫「篩選」，清單跟著換
    function Filter() {
        const only = query.elements.only.value;
        All('[data-only]', query).forEach((one) => {
            one.classList.toggle('active', one.dataset.only === only);
            one.setAttribute('aria-current', String(one.dataset.only === only));
        });
        One('#wmFilter span').textContent = One('[data-only].active span:last-child', query)?.textContent ?? '篩選';
        Seek();
    }

    query.addEventListener('submit', (event) => {
        event.preventDefault();
        clearTimeout(typing);
        Seek();
    });
    find.addEventListener('input', () => {
        clearTimeout(typing);
        typing = setTimeout(Seek, 300);
    });
    On(query, 'change', '[name="only"]', Filter);
    On(query, 'click', '[data-only]', (one) => {
        One('#wmPicked').value = one.dataset.only;
        One('#wmPicked').checked = true;
        Filter();
    });

    On(query, 'click', '[data-scope]', (one) => {
        Scope(one.dataset.scope);
        Seek();
        Land(find);
    });

    On(query, 'click', '[data-sort]', (one) => {
        One('#wmSort').value = one.dataset.sort;
        One('#wmDesc').value = one.dataset.desc;
        Labels();
        List();
    });
    One('#wmTurn').addEventListener('click', () => {
        One('#wmDesc').value = 1 - One('#wmDesc').value;
        Labels();
        List();
    });

    On(rows, 'change', '.wm-tick', (one) => {
        if (one.checked) picked.add(one.value); else picked.delete(one.value);
        Ticks();
    });
    One('#wmUnpick').addEventListener('click', () => {
        const first = [...picked][0];
        picked.clear();
        Ticks();
        Land(document.getElementById('wm-tick-' + first));
    });
    One('#wmMove').addEventListener('show.bs.dropdown', async (event) => {
        const at = One('#wmScope').value === 'all' ? '' : One('#wmAt').value;
        await Put(One('#wmPlaces'), box.dataset.places + '?' + new URLSearchParams({ box: at }));
        window.bootstrap.Dropdown.getOrCreateInstance(event.target).update();
    });

    open.addEventListener('submit', async (event) => {
        event.preventDefault();
        await See(event.submitter.value, '');
        Boxes();
        if (rows.offsetParent === null) Land(One('#wmTitle', letter));
    });

    // 打開設定：先離開正在寫的；從一封信打開的停在規則、帶好寄件者
    async function Settle(from, target) {
        await (write.hidden ? Leave() : See('', ''));
        if (!await Put(settings, box.dataset.settings + '?' + new URLSearchParams({ from }))) return;
        Setting(true);
        Land(One(target, settings));
    }

    One('#wmGear').addEventListener('click', () => Settle('', '#wmSetTitle'));
    On(letter, 'click', '[data-rule-from]', (one) => Settle(one.dataset.ruleFrom, '#wmRuleSender'));

    On(settings, 'click', '[data-unset]', (one, event) => {
        Setting(false);
        if (event.detail === 0) Land(One('#wmGear'));
    });

    On(settings, 'click', '[data-rule-open]', async (one) => {
        await Rules(one.dataset.ruleOpen);
        Land(One('#wmRuleSender', settings));
    });
    On(settings, 'click', '[data-rule-shut]', async (one) => {
        const id = One('[name="id"]', one.form).value;
        await Rules('');
        Back(id);
    });

    // 存設定：送出簽名、規則的表單，結果寫在按鈕旁
    async function Store(form, says, submitter) {
        window.Sending(form, true, submitter);
        const answer = await Reply(form.getAttribute('action'), new FormData(form));
        window.Sending(form, false);
        says.textContent = answer.message;
        says.classList.toggle('sp-warn', answer.kind !== 'success');
        return answer;
    }

    On(settings, 'submit', '#FormDataSignature', (form, event) => {
        event.preventDefault();
        const over = One('.rf-edit[aria-invalid="true"]', form);
        if (over) {
            over.focus();
            return;
        }
        Store(form, One('#wmSignSays', form), event.submitter);
    });

    On(settings, 'submit', '#FormDataRule', async (form, event) => {
        event.preventDefault();
        const answer = await Store(form, One('#wmRuleSays', form), event.submitter);
        if (answer.kind !== 'success') return;

        await Rules('');
        One('#wmRuleSaid', settings).textContent = answer.message;
        One('#wmRuleSaid', settings).hidden = false;
        Back(answer.id);
        Fresh();
    });

    // 改簽名、改規則時：上一次的結果收起來
    const Calm = (form) => All('#wmSignSays, #wmRuleSays', form).forEach((one) => { one.textContent = ''; });
    On(settings, 'input', 'form', Calm);
    On(settings, 'change', 'form', Calm);

    let counting = 0;
    let counted = 0;
    // 符合幾封：規則表單改了條件後停一下再跟站台要
    function Recount(one) {
        clearTimeout(counting);
        counting = setTimeout(async () => {
            const turn = ++counted;
            const count = await Reply(box.dataset.rulecount, new FormData(one.closest('form')));
            if (typeof count !== 'number' || turn !== counted || !one.isConnected) return;
            One('#wmRuleCount', settings).textContent = count;
            One('#wmRuleNow', settings).setAttribute('aria-label', '同時套用到現在符合的 ' + count + ' 封信');
        }, 300);
    }
    On(settings, 'input', '#FormDataRule [data-count]', Recount);
    On(settings, 'change', '#FormDataRule [data-count]', Recount);

    On(settings, 'change', '#FormDataRule combo-field', (one) => {
        if (one.value) All('[data-pick="' + one.getAttribute('fid') + '"]', settings).forEach((tick) => { tick.checked = true; });
    });

    On(read, 'click', '[data-back]', async () => {
        const id = At();
        await Leave();
        box.removeAttribute('data-open');
        await Fresh();
        Land(document.getElementById('wm-see-' + id) || One('#wmCompose'));
    });

    fresh.addEventListener('submit', async (event) => {
        event.preventDefault();
        const kind = event.submitter.name;
        const id = event.submitter.value;

        await Leave();
        if (!await Put(write, fresh.action, Body([['kind', kind], ['id', id]]))) return;
        Show('write', true);
        Setting(false);
        Fresh();
        Land(One(['new', 'forward'].includes(kind) ? '#wm-to' : '#wm-body', write));
    });

    On(write, 'click', '#wmCancel', async (one) => {
        const form = one.form;
        clearTimeout(saving);
        write.innerHTML = '';
        await line;

        const id = One('[name="id"]', form).value;
        if (id) await Post(box.dataset.drop, [['id', id]]);
        await See('', '');
        await Fresh();
        Land(One('#wmCompose'));
    });

    write.addEventListener('input', (event) => {
        const { name, form } = event.target;
        if (!name) return;
        form.dataset.dirty = '1';
        One('#wmSays', form).textContent = '';
        clearTimeout(saving);
        saving = setTimeout(() => Save(form), 1000);
    });

    // 收件者建議：在收件者、副本、密件副本底下列公司人員和往來過的信箱
    const fields = '#wm-to, #wm-cc, #wm-bcc';
    // 打到一半的字：那一格最後一個逗號後面的字
    const Word = (field) => field.value.slice(0, field.selectionStart).split(/[,;，；]/).pop().trim().toLowerCase();

    // 收起建議：清單關掉
    function Hush() {
        All('#wmSuggest', write).forEach((list) => list.classList.remove('show'));
        All(fields, write).forEach((field) => field.setAttribute('aria-expanded', 'false'));
    }

    // 列出建議：名字或信箱含打的字的，最多 8 個，下面放不下往上開
    function Suggest(field) {
        const list = One('#wmSuggest', write);
        const word = Word(field);
        const taken = field.value.toLowerCase().split(/[,;，；]/).map((one) => one.trim());
        const seen = new Set();

        All('.wm-person', list).forEach((one) => {
            const address = one.dataset.address.toLowerCase();
            const hit = word !== '' && seen.size < 8 && !seen.has(address) && !taken.includes(address) && one.dataset.find.toLowerCase().includes(word);
            if (hit) seen.add(address);
            one.parentElement.hidden = !hit;
            one.classList.remove('active');
        });

        const edge = field.getBoundingClientRect();
        list.classList.toggle('show', seen.size > 0);
        list.style.left = edge.left + 'px';
        list.style.width = edge.width + 'px';
        const high = list.offsetHeight;
        const above = edge.bottom + high + 2 > window.innerHeight && edge.top > high;
        list.style.top = (above ? edge.top - high - 2 : edge.bottom + 2) + 'px';
        list.dataset.field = field.id;
        field.setAttribute('aria-expanded', String(seen.size > 0));
    }

    // 選一個建議：正在打的字換成那個信箱，後面接逗號
    function Take(one) {
        const field = document.getElementById(One('#wmSuggest', write).dataset.field);
        const head = field.value.slice(0, field.selectionStart).replace(/[^,;，；]*$/, '').trimEnd();
        const tail = field.value.slice(field.selectionStart).replace(/^[^,;，；]*[,;，；]?\s*/, '');
        const front = (head + ' ' + one.dataset.address + ', ').trimStart();
        field.value = front + tail;
        field.setSelectionRange(front.length, front.length);
        field.focus();
        field.dispatchEvent(new Event('input', { bubbles: true }));
        Hush();
    }

    On(write, 'input', fields, Suggest);
    On(write, 'focusout', fields, (field, event) => {
        if (!event.relatedTarget?.closest('#wmSuggest')) Hush();
    });
    write.addEventListener('scroll', Hush, true);
    On(write, 'mousedown', '.wm-person', (one, event) => event.preventDefault());
    On(write, 'click', '.wm-person', Take);

    On(write, 'keydown', '.wm-field', (field, event) => {
        if (event.key === 'Enter') event.preventDefault();
    });

    On(write, 'keydown', fields, (field, event) => {
        const list = All('#wmSuggest.show li:not([hidden]) .wm-person', write);
        const now = list.findIndex((one) => one.classList.contains('active'));
        if (list.length === 0) return;

        if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
            const next = event.key === 'ArrowDown' ? (now + 1) % list.length : (Math.max(now, 0) + list.length - 1) % list.length;
            list.forEach((one, at) => one.classList.toggle('active', at === next));
            list[next].scrollIntoView({ block: 'nearest' });
            event.preventDefault();
        } else if (event.key === 'Enter' && now >= 0) {
            Take(list[now]);
            event.preventDefault();
        } else if (event.key === 'Escape') {
            Hush();
            event.preventDefault();
        }
    });

    On(write, 'change', '#wmPickFile', async (picker) => {
        const form = picker.form;
        const files = [...picker.files];

        await Save(form);
        for (const file of files) {
            const answer = file.size > 20 * 1048576 ? { kind: 'error', message: '附件合計最多 20MB' } : await Reply(box.dataset.attach, Body([['id', One('[name="id"]', form).value], ['file', file]]));
            if (answer.kind !== 'success') One('#wmSays', form).textContent = answer.message;
        }
        picker.value = '';
        Files(form);
        List();
    });

    On(write, 'click', '[data-detach]', async (one) => {
        const form = One('form', write);
        One('[name="skip"]', form).value += ' ' + one.dataset.detach;
        await Save(form);
        Files(form);
    });

    write.addEventListener('submit', async (event) => {
        event.preventDefault();
        const form = event.target;

        window.Sending(form, true, One('#wmSend', form));
        await Save(form);
        const answer = await Reply(form.getAttribute('action'), new FormData(form));
        window.Sending(form, false);

        if (answer.kind !== 'success') {
            One('#wmSays', form).textContent = answer.message;
            return;
        }

        write.innerHTML = '';
        One('#wmAt').value = 'sent';
        find.value = '';
        await See(answer.id, '');
        await Fresh();
        Land(One('#wmTitle', letter));
    });

    window.addEventListener('pagehide', () => All('form[data-dirty]', write).forEach((form) => navigator.sendBeacon(box.dataset.save, new FormData(form))));

    // 一次處理好幾封：已選信件一次送出去，做成了勾的都拿掉；正在看、正在寫的那一封搬走了就收起來
    async function Many(what, values) {
        const ids = [...picked];
        const lost = Lost();
        const sent = { delete: ids.filter((id) => !lost.includes(id)), read: Unread() }[what] ?? ids;
        const held = ids.includes(At());
        if (held && what !== 'read') await Leave();

        const done = await Post(box.dataset[what], [...sent.map((id) => ['id', id]), ...(what === 'delete' ? lost.map((id) => ['gone', id]) : []), ...Object.entries(values).filter(([key]) => key !== 'id')]);
        if (done) picked.clear();
        if (held) await See(what === 'read' ? At() : '', '1');
        await Fresh();
        if (done) Land(One('#wmAll'));
    }

    On(box, 'click', '[data-do]', async (one) => {
        const { do: what, then, ...values } = one.dataset;
        if (one.closest('#wmMany')) {
            Many(what, values);
            return;
        }
        if (!await Post(box.dataset[what], Object.entries(values))) return;

        switch (what) {
            case 'unrule':
                await Rules('');
                Back('');
                break;
            case 'unfolder':
                await Fresh();
                if (box.hasAttribute('data-set')) Rules('');
                break;
            case 'readall':
                if (!letter.hidden) await See(At(), '1');
                Fresh();
                break;
            default:
                await See(then === 'leave' ? '' : values.id, '1');
                Fresh();
        }
    });

    setInterval(() => {
        if (!document.hidden) Fresh();
    }, 30000);

    Fresh();
})();
