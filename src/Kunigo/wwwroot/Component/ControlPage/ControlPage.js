'use strict';

(function () {
    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const picks = One('#cpPicks');
    const body = One('#cpBody');
    const log = One('#cpLog');
    const says = One('#cpSays');
    const key = One('#cpKey');
    const panes = [...body.children];
    const turns = new WeakMap();
    const drawn = new WeakMap();
    let at = picks;
    let saving = false;
    let made = 0;

    // 清單送出的：新增、改過的整個送，移除的只送代號（gone），換過順序的沒改過的只送排第幾（seats），其他的不送
    const Rows = (data, list) => {
        const held = list.dataset.order.split(',').filter(Boolean);
        const items = All(':scope > [data-key]', list);
        const keys = items.map((one) => one.dataset.key);
        const moved = keys.join(',') !== [...held.filter((one) => keys.includes(one)), ...keys.filter((one) => !held.includes(one))].join(',');
        data.delete(list.id + '.Index');
        items.forEach((item, seat) => {
            const one = item.dataset.key;
            const mine = !held.includes(one) || Edits(item).length > 0;
            const into = mine ? list.id : 'seats';
            if (!mine) [...data.keys()].filter((name) => name.startsWith(list.id + '[' + one + '].')).forEach((name) => data.delete(name));
            if (mine || moved) data.append(into + '.Index', one);
            if (!mine && moved) data.set('seats[' + one + '].id', one);
            if (moved) data.set(into + '[' + one + '].position', seat + 1);
        });
        held.filter((one) => !keys.includes(one)).forEach((one) => data.append('gone', one));
    };

    // 表單現在的值，加上多給的欄位
    const Fields = (form, more) => {
        const data = new FormData(form);
        All('[data-order]', form).forEach((list) => Rows(data, list));
        Object.entries(more || {}).forEach(([name, value]) => data.set(name, value));
        return data;
    };

    // 跟站台要、送給站台：帶著表單就是送出表單現在的值和多給的欄位；連不上是 null
    const ask = (url, form, more) => window.Ask(url, form ? { method: 'POST', body: Fields(form, more) } : {});

    // 清單現在的順序：每一個的代號用逗號接起來
    const Keys = (list) => All(':scope > [data-key]', list).map((one) => one.dataset.key).join(',');

    // 頭尾：排得了順序的清單，第一個不能再往上、最後一個不能再往下
    const Ends = (list) => All(':scope > [data-key]', list).forEach((item, seat, items) => {
        All('[data-move="up"]', item).forEach((one) => { one.disabled = seat === 0; });
        All('[data-move="down"]', item).forEach((one) => { one.disabled = seat === items.length - 1; });
    });

    // 改過的格子：開關、打字的格子跟畫出來時不一樣，下拉選單跟存好的值不一樣；沒出現的那一組欄位不算
    const Edits = (box) => [
        ...All('.form-check-input', box).filter((one) => one.checked !== one.defaultChecked),
        ...All('.form-control:enabled:not(.cbf-trigger)', box).filter((one) => one.value !== one.defaultValue),
        ...All('combo-field[data-was]', box).filter((one) => !one.closest('fieldset:disabled') && one.value !== one.dataset.was)
    ];

    // 一塊裡改了哪幾項的名稱：格子改過，清單的順序跟存好的不一樣
    const Changed = (box) => [...new Set([
        ...Edits(box),
        ...All('[data-order]', box).filter((list) => Keys(list) !== list.dataset.order)
    ].map((one) => one.closest('[data-name]').dataset.name))];

    // 卡片上的「尚未儲存」，和最上面那一列：那一句話（存好了、存不進去的原因）、改了哪幾項、「取消」「儲存」
    function Mark() {
        All('[data-page]', picks).forEach((card) => card.toggleAttribute('data-changed', panes.some((one) => [one.id.replace('cp-', ''), one.dataset.back].includes(card.dataset.page) && Changed(one).length > 0)));

        const forms = All('form', at);
        const changed = Changed(at);
        const note = at.dataset.note;
        says.textContent = [note, changed.length > 0 && says.dataset.some + changed.join('、'), forms.length > 0 && says.dataset.none].filter(Boolean)[0] || '';
        says.className = 'me-auto ' + [note && at.dataset.look, !note && changed.length > 0 && 'text-body', 'sp-cap'].filter(Boolean)[0];
        One('#cpActs').hidden = forms.length === 0;
        One('#cpCancel').hidden = changed.length === 0;
        One('#cpCancel').disabled = saving;
        One('#cpSave').disabled = changed.length === 0 || saving;
    }

    // 一塊的那一句話：寫在最上面那一列，直到它的欄位再改、換到別的一塊
    function Tell(box, look, text) {
        box.dataset.note = text;
        box.dataset.look = look;
        Mark();
    }

    // 一塊動過了：它的那一句話收掉，重算改了哪幾項
    function Edited(box) {
        delete box.dataset.note;
        Mark();
    }

    // 換內容：跟站台要這個容器的部分視圖放進去，跟畫著的一樣就不動。同一個容器連要兩次，只放後面那一次的；quiet 是自己更新的那一次，要不到就等下一次
    async function Load(box, url, quiet) {
        const turn = (turns.get(box) || 0) + 1;
        turns.set(box, turn);
        const back = await ask(url);
        const html = back && await back.text().catch(() => null);
        if (turns.get(box) !== turn || (quiet && (html === null || html === drawn.get(box)))) return;

        if (html === null) {
            Tell(at, 'sp-warn', window.Lost());
            return;
        }
        const held = box.contains(document.activeElement) && document.activeElement.id;
        drawn.set(box, html);
        box.innerHTML = html;
        window.lucide.createIcons();
        All('[data-order]', box).forEach(Ends);
        if (held) document.getElementById(held)?.focus({ preventScroll: true });
        Mark();
    }

    // 清單裡的一個：展開它、游標停在它那一列；new 是還沒存的那一個，沒有就新增一個
    function Point(box, item) {
        const list = One('[data-order]', box);
        const found = One(item === 'new' ? ':scope > [data-key^="n"]' : ':scope > [data-key="' + item + '"]', list);
        if (found) {
            One('details', found).open = true;
            One('summary', found).focus();
        } else if (item === 'new') {
            Add(One('[data-add]', box));
        }
    }

    // 打開一份設定，沒給是哪一份就回到卡片；改了還沒存的留著，其他的重新要；item 是清單裡要展開的那一個，一次只看一筆的（data-each）是哪一筆
    async function Open(name, item) {
        const last = at;
        at = (name && document.getElementById('cp-' + name)) || picks;
        [picks, ...panes].forEach((one) => { delete one.dataset.note; });
        picks.hidden = at !== picks;
        One('#cpOpen').hidden = at === picks;
        panes.forEach((one) => { one.hidden = one !== at; });
        One('#cpSide').hidden = !at.dataset.log;
        One('#cpTitle').textContent = at.dataset.title || '';
        One('#cpAbout').textContent = at.dataset.about || '';
        One('#cpBackTo').textContent = at.dataset.back ? '返回' + One('#cp-' + at.dataset.back).dataset.title : '返回設定';
        if (at.dataset.each) {
            const held = Changed(at).length > 0 && at.dataset.item !== item;
            if (!held) {
                at.dataset.item = item || '0';
                at.dataset.swap = at.dataset.each + '?id=' + at.dataset.item;
            }
            if (held) Tell(at, 'sp-warn', says.dataset.first);
        }
        Mark();

        const mine = at;
        const left = [];
        if (Changed(at).length === 0) left.push(Load(at, at.dataset.swap));
        else All('[data-live]', at).forEach((one) => Load(one, one.dataset.live, true));
        if (at.dataset.log) left.push(Load(log, at.dataset.log));
        await left[0];
        if (at !== mine) return;
        if (item && !at.dataset.each) Point(at, item);
        else if (at !== picks && last !== at) One('#cpBack').focus({ preventScroll: true });
    }

    // 送給站台：一塊的表單送到一個網址；改了站台網址的先檢查它；做不成寫原因；站台回了要去的網址就過去；其他的寫結果，重新要這一塊、卡片和紀錄
    async function Send(box, url, form, more) {
        saving = true;
        Edited(box);
        if (form && form.dataset.walk && One('[data-role="site"]', form).value !== One('[data-role="site"]', form).defaultValue) await window.WalkAddress(form);
        const back = await ask(url, form, more);
        const answer = (back && await back.json().catch(() => null)) || { kind: 'error', message: window.Lost() };
        saving = false;

        if (answer.kind !== 'success') {
            Tell(box, 'sp-warn', answer.message);
            return;
        }
        if (answer.url) {
            window.location.assign(answer.url);
            return;
        }
        if (box.dataset.back) {
            box.replaceChildren();
            One('#cpBack').click();
            Tell(at, 'sp-done', answer.message + ' ' + answer.name);
            return;
        }
        Tell(box, 'sp-done', answer.message + ' ' + answer.name);
        await Promise.all([...new Set([box, picks])].map((one) => Load(one, one.dataset.swap)).concat(at === box && box.dataset.log ? Load(log, box.dataset.log) : []));
        Mark();
    }

    // 做一件事（例：連接）：有修改還沒儲存就不做，寫要先儲存
    function Post(hit) {
        if (panes.some((one) => Changed(one).length > 0)) Tell(at, 'sp-warn', says.dataset.first);
        else if (!saving) Send(at, hit.dataset.post, key);
    }

    // 清單：新增一個（照 template 多一個、展開著、游標停在第一格）
    function Add(hit) {
        const list = One(hit.dataset.into);
        made += 1;
        list.insertAdjacentHTML('beforeend', One(hit.dataset.add).innerHTML.split('__key__').join('n' + made));
        window.lucide.createIcons();
        Ends(list);
        One('.form-control', list.lastElementChild).focus();
        Edited(at);
    }

    // 清單：往上移、往下移；游標留在按的那一顆，那一顆不能再按了就停在這一個的那一列
    function Move(hit) {
        const item = hit.closest('[data-key]');
        if (hit.dataset.move === 'up') item.previousElementSibling.before(item);
        else item.nextElementSibling.after(item);
        Ends(item.parentElement);
        (hit.disabled ? One('summary', item) : hit).focus();
        Edited(at);
    }

    // 清單：移除一個（按「儲存」之後才真的移除）
    function Remove(hit) {
        const list = hit.closest('[data-key]').parentElement;
        hit.closest('[data-key]').remove();
        Ends(list);
        Edited(at);
    }

    // 欄位變了：那一句話收掉；跟著這一格變的字換掉
    function Touch(event) {
        delete at.dataset.note;
        if (event.target.dataset.echo) One(event.target.dataset.echo).textContent = event.target.value.trim();
        queueMicrotask(Mark);
    }
    body.addEventListener('input', Touch);
    body.addEventListener('change', Touch);

    [picks, body].forEach((box) => box.addEventListener('click', (event) => {
        [['[data-add]', Add], ['[data-move]', Move], ['[data-remove]', Remove], ['[data-post]', Post]]
            .map(([selector, run]) => ({ hit: event.target.closest(selector), run }))
            .filter((one) => one.hit)
            .forEach((one) => one.run(one.hit));
    }));

    body.addEventListener('submit', (event) => {
        event.preventDefault();
        if (!saving) Send(at, event.target.action, event.target);
    });
    One('#cpSave').addEventListener('click', () => One('form', at).requestSubmit());
    One('#cpCancel').addEventListener('click', () => {
        delete at.dataset.note;
        Load(at, at.dataset.swap);
    });

    // 自己更新：看得到的那一塊和它裡面標了 data-live 的，每 5 秒重新要
    setInterval(() => {
        if (document.hidden || saving || at.offsetParent === null) return;
        [at, ...All('[data-live]', at)].filter((one) => one.dataset.live).forEach((one) => Load(one, one.dataset.live, true));
    }, 5000);

    window.ControlPage = { Open, Send: (url, more) => Send(at, url, key, more) };
})();
