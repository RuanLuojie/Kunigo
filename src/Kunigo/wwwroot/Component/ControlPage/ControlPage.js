'use strict';

// ControlPage.js｜控制台：動手調整設定的頁共用的行為
//
// 畫面都是站台畫的：頁面只有外框，每一塊是一支部分視圖。這裡只做四件事：
//   1. 換內容：有 data-swap（網址）的容器跟站台要它的部分視圖放進去；有 data-send 的帶著它所在的表單現在的值去要
//   2. 看表單改了哪幾項：寫在最上面那一列，功能區塊那一列標上 data-changed
//   3. 送出表單：存不進去的原因寫在最上面那一列，填的值留著；存好了，那一個表單、功能、紀錄跟站台重新要
//   4. 清單的新增、往上移、往下移、移除；「複製」；跟著一格的字變的那一段
//
// 標記上的約定：
//   #cpPicks 功能（role="tablist"，每一列是 Bootstrap 的 tab）；#cpBody 工作區（一個 .tab-pane 一份設定，data-key 是它的代號、data-log 是它的紀錄的網址）；#cpLog 紀錄
//   #cpSays 最上面那一列的字（data-none、data-some、data-lost、data-copied、data-uncopied 是每一句固定的字）；#cpActs 包著 #cpCancel、#cpSave
//   data-name：這一格（或這一組）叫什麼，改了就列在最上面那一列
//   combo-field 的 data-was 是存好的值；清單的 data-order 是存好的順序，清單裡每一個的 data-key 是它的代號
//   data-refresh：這一格換了值，就重新要它指到的那個容器的內容
//   data-add（新增那顆）指到 template，data-into 指到清單；template 裡的 __key__ 換成新的代號
//   data-move（up、down）、data-remove：清單裡的一個往上移、往下移、移除
//   data-copy 指到要複製的那一段字，data-name 是它叫什麼；data-echo 指到跟著這一格的字變的那一段
//   data-says：沒有表單的那一份設定，最上面那一列寫的字
//
// 一個容器換好內容，那個容器發 cp:loaded（往上傳），頁面自己的腳本接著做自己的事。
(function () {
    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const picks = One('#cpPicks');
    const body = One('#cpBody');
    const log = One('#cpLog');
    const says = One('#cpSays');
    const pane = () => One(':scope > .tab-pane.active', body);
    const turns = new WeakMap();
    let saving = false;
    let made = 0;

    // 跟站台要、送給站台：帶著表單就是送出表單現在的值；連不上、登入過期被帶去登入頁是 null
    const ask = (url, form) => fetch(url, [form].filter(Boolean).map((one) => ({ method: 'POST', body: new FormData(one) }))[0])
        .then((back) => [back].filter((one) => one.ok && !one.redirected)[0] || null).catch(() => null);

    // 清單現在的順序：每一個的代號用逗號接起來
    const Keys = (list) => All(':scope > [data-key]', list).map((one) => one.dataset.key).join(',');

    // 清單的第一個不能再往上、最後一個不能再往下
    const Ends = (list) => All(':scope > [data-key]', list).forEach((item, seat, items) => {
        One('[data-move="up"]', item).disabled = seat === 0;
        One('[data-move="down"]', item).disabled = seat === items.length - 1;
    });

    // 一個表單改了哪幾項的名稱：開關、打字的格子跟畫出來時不一樣，下拉選單跟存好的值不一樣，清單的順序跟存好的不一樣；沒出現的那一組欄位不算
    const Changed = (form) => [...new Set([
        ...All('.form-check-input', form).filter((one) => one.checked !== one.defaultChecked),
        ...All('.form-control:enabled', form).filter((one) => one.value !== one.defaultValue),
        ...All('combo-field[data-was]', form).filter((one) => !one.closest('fieldset:disabled') && one.value !== one.dataset.was),
        ...All('[data-order]', form).filter((list) => Keys(list) !== list.dataset.order)
    ].map((one) => one.closest('[data-name]').dataset.name))];

    // 功能區塊每一列的「尚未儲存」，和最上面那一列：那一份設定的那一句話（存好了、存不進去的原因）、改了哪幾項、「取消」「儲存」
    function Mark() {
        All(':scope > .tab-pane', body).forEach((one) => {
            const changed = All('form', one).flatMap(Changed);
            All('[data-bs-target="#' + one.id + '"]', picks).forEach((tab) => tab.toggleAttribute('data-changed', changed.length > 0));
        });

        const now = pane();
        const forms = All('form', now);
        const changed = forms.flatMap(Changed);
        const note = now.dataset.note;
        says.textContent = [note, ...All('[data-says]', now).map((one) => one.dataset.says), changed.length > 0 && says.dataset.some + changed.join('、'), forms.length > 0 && says.dataset.none].filter(Boolean)[0] || '';
        says.className = 'me-auto ' + [note && now.dataset.look, !note && changed.length > 0 && 'text-body', 'sp-cap'].filter(Boolean)[0];
        One('#cpActs').hidden = forms.length === 0;
        One('#cpCancel').hidden = changed.length === 0;
        One('#cpCancel').disabled = saving;
        One('#cpSave').disabled = changed.length === 0 || saving;
    }

    // 一份設定的那一句話：寫在最上面那一列，直到它的欄位再改、換到別的設定
    function Tell(box, look, text) {
        box.dataset.note = text;
        box.dataset.look = look;
        Mark();
    }

    // 一份設定動過了：它的那一句話收掉，重算改了哪幾項
    function Edited(box) {
        delete box.dataset.note;
        Mark();
    }

    // 換內容：跟站台要這個容器的部分視圖放進去；裡面還有要換內容的容器就接著要。同一個容器連要兩次，只放後面那一次的
    async function Load(box, url) {
        const turn = (turns.get(box) || 0) + 1;
        turns.set(box, turn);
        box.setAttribute('aria-busy', 'true');
        const back = await ask(url || box.dataset.swap, [box.closest('form')].filter(() => box.hasAttribute('data-send'))[0]);
        const html = await [back].filter(Boolean).map((one) => one.text()).concat([null])[0];
        const last = turns.get(box) === turn;

        [html].filter((text) => last && text !== null).forEach((text) => {
            const held = [document.activeElement].filter((one) => box.contains(one)).map((one) => one.id)[0];
            box.innerHTML = text;
            window.lucide.createIcons();
            // 換進來的 tab 交給 Bootstrap：方向鍵在每一列之間移動
            All('[data-bs-toggle="tab"]', box).forEach((one) => window.bootstrap.Tab.getOrCreateInstance(one));
            All('[data-order]', box).forEach(Ends);
            [held].filter(Boolean).map((id) => document.getElementById(id)).filter(Boolean).forEach((one) => one.focus({ preventScroll: true }));
            box.dispatchEvent(new CustomEvent('cp:loaded', { bubbles: true }));
            All('[data-swap]', box).forEach((inner) => Load(inner));
        });
        [box].filter(() => last).forEach((one) => one.setAttribute('aria-busy', 'false'));
        [pane()].filter(() => last && html === null).forEach((one) => Tell(one, 'sp-warn', says.dataset.lost));
        Mark();
    }

    // 功能區塊：帶著工作區現在開著哪一個去要
    const LoadPicks = () => Load(picks, picks.dataset.swap + '?at=' + encodeURIComponent(pane().dataset.key));

    // 儲存：送出一個表單
    async function Save(form) {
        const box = form.closest('.tab-pane');
        saving = true;
        Edited(box);
        const back = await ask(form.action, form);
        const answer = await [back].filter(Boolean).map((one) => one.json().catch(() => null)).concat([null])[0] || { kind: 'error', message: says.dataset.lost };
        saving = false;

        // 存不進去：寫原因，填的值留著
        [answer].filter((one) => one.kind !== 'success').forEach((one) => Tell(box, 'sp-warn', one.message));
        // 存好了：這一個表單換成站台現在的樣子，功能區塊的狀態、紀錄一起重新要
        await Promise.all([answer].filter((one) => one.kind === 'success').flatMap((one) => {
            Tell(box, 'sp-done', one.message + ' ' + one.name);
            return [Load(box), LoadPicks(), ...[pane()].filter((now) => now === box).map((now) => Load(log, now.dataset.log))];
        }));
        Mark();
    }

    // 清單：新增一個（照 template 多一個、展開著、游標停在第一格）
    function Add(hit) {
        const list = One(hit.dataset.into);
        made += 1;
        list.insertAdjacentHTML('beforeend', One(hit.dataset.add).innerHTML.split('__key__').join('n' + made));
        window.lucide.createIcons();
        Ends(list);
        One('.form-control', list.lastElementChild).focus();
        Edited(list.closest('.tab-pane'));
    }

    // 清單：往上移、往下移；游標留在按的那一顆，那一顆不能再按了就停在這一個的那一列
    function Move(hit) {
        const item = hit.closest('[data-key]');
        ({
            up: () => [item.previousElementSibling].filter(Boolean).forEach((other) => other.before(item)),
            down: () => [item.nextElementSibling].filter(Boolean).forEach((other) => other.after(item))
        })[hit.dataset.move]();
        Ends(item.parentElement);
        [hit, One('summary', item)].filter((one) => !one.disabled)[0].focus();
        Edited(item.closest('.tab-pane'));
    }

    // 清單：移除一個（按「儲存」之後才真的移除）
    function Remove(hit) {
        const list = hit.closest('[data-key]').parentElement;
        hit.closest('[data-key]').remove();
        Ends(list);
        Edited(list.closest('.tab-pane'));
    }

    // 複製一段字
    function Copy(hit) {
        const box = hit.closest('.tab-pane');
        navigator.clipboard.writeText(One(hit.dataset.copy).textContent)
            .then(() => Tell(box, 'sp-done', says.dataset.copied + hit.dataset.name), () => Tell(box, 'sp-warn', says.dataset.uncopied));
    }

    // 欄位變了：那一份設定的那一句話收掉；跟著這一格變的字換掉；要重新要內容的容器重新要
    function Touch(event) {
        All(':scope > .tab-pane', body).filter((one) => one.contains(event.target)).forEach((one) => { delete one.dataset.note; });
        [event.target.dataset.echo].filter(Boolean).forEach((to) => { One(to).textContent = event.target.value.trim(); });
        [event.target].filter((one) => event.type === 'change' && one.matches('[data-refresh]')).forEach((one) => Load(One(one.dataset.refresh)));
        // 下拉選單發出 change 之後才把自己收起來，等它做完才算改了哪幾項
        queueMicrotask(Mark);
    }
    body.addEventListener('input', Touch);
    body.addEventListener('change', Touch);

    // 工作區裡的按鈕：清單的新增、往上移、往下移、移除，「複製」
    body.addEventListener('click', (event) => {
        [['[data-add]', Add], ['[data-move]', Move], ['[data-remove]', Remove], ['[data-copy]', Copy]]
            .map(([selector, run]) => ({ hit: event.target.closest(selector), run }))
            .filter((one) => one.hit)
            .forEach((one) => one.run(one.hit));
    });

    // 送出：都由這裡送，頁面不離開
    body.addEventListener('submit', (event) => {
        event.preventDefault();
        [event.target].filter(() => !saving).forEach(Save);
    });
    One('#cpSave').addEventListener('click', () => All('form', pane()).forEach((form) => form.requestSubmit()));

    // 取消：這一個表單換回站台現在的樣子
    One('#cpCancel').addEventListener('click', () => {
        const now = pane();
        delete now.dataset.note;
        Load(now);
    });

    // 換到另一份設定：每一份的那一句話收掉；還沒要過的這時才要；紀錄換成它的；內容區捲回最上面
    picks.addEventListener('shown.bs.tab', () => {
        const now = pane();
        All(':scope > .tab-pane', body).forEach((one) => { delete one.dataset.note; });
        [now].filter((one) => one.childElementCount === 0).forEach((one) => Load(one));
        Load(log, now.dataset.log);
        One('#main').scrollTop = 0;
        Mark();
    });

    // 打開：功能區塊、開著的那一份設定、它的紀錄
    LoadPicks();
    Load(pane());
    Load(log, pane().dataset.log);
})();
