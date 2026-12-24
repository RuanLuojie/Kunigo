'use strict';

window.StandardPage = (function () {
    const ROW = 4;
    const LOG_PAGE = 20;
    const LOG_FEW = 5;
    const CHUNK = 500;
    const NEAR = 50;

    const icons = {
        plus: '<path d="M5 12h14"></path><path d="M12 5v14"></path>',
        pencil: '<path d="M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z"></path><path d="m15 5 4 4"></path>',
        trash: '<path d="M3 6h18"></path><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"></path><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"></path><line x1="10" x2="10" y1="11" y2="17"></line><line x1="14" x2="14" y1="11" y2="17"></line>',
        ban: '<circle cx="12" cy="12" r="10"></circle><path d="m4.9 4.9 14.2 14.2"></path>',
        download: '<path d="M12 15V3"></path><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"></path><path d="m7 10 5 5 5-5"></path>',
        upload: '<path d="M12 3v12"></path><path d="m17 8-5-5-5 5"></path><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"></path>',
        alert: '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"></path><path d="M12 9v4"></path><path d="M12 17h.01"></path>',
        save: '<path d="M15.2 3a2 2 0 0 1 1.4.6l3.8 3.8a2 2 0 0 1 .6 1.4V19a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"></path><path d="M17 21v-7a1 1 0 0 0-1-1H8a1 1 0 0 0-1 1v7"></path><path d="M7 3v4a1 1 0 0 0 1 1h7"></path>',
        columns: '<rect width="18" height="18" x="3" y="3" rx="2"></rect><path d="M9 3v18"></path><path d="M15 3v18"></path>',
        copy: '<rect width="14" height="14" x="8" y="8" rx="2" ry="2"></rect><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"></path>',
        history: '<path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"></path><path d="M3 3v5h5"></path><path d="M12 7v5l4 2"></path>',
        grip: '<circle cx="9" cy="12" r="1"></circle><circle cx="9" cy="5" r="1"></circle><circle cx="9" cy="19" r="1"></circle><circle cx="15" cy="12" r="1"></circle><circle cx="15" cy="5" r="1"></circle><circle cx="15" cy="19" r="1"></circle>',
        left: '<path d="m15 18-6-6 6-6"></path>',
        right: '<path d="m9 18 6-6-6-6"></path>',
            unfold: '<path d="m6 9 6 6 6-6"></path>',
        check: '<path d="M20 6 9 17l-5-5"></path>',
        link: '<path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"></path><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"></path>',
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
    // 複製：把一格的字放進剪貼簿，按鈕上的字換成「已複製」；瀏覽器不給寫剪貼簿時選起那一格的字再複製，還是不行就換成「已選起來」，選起來的字由使用者自己複製
    const copyText = (node, label) => {
        const range = document.createRange();
        const older = () => { range.selectNodeContents(node); getSelection().removeAllRanges(); getSelection().addRange(range); return document.execCommand('copy'); };
        return (navigator.clipboard ? navigator.clipboard.writeText(node.textContent) : Promise.reject(new Error('no clipboard')))
            .then(() => true, older)
            .then((done) => { label.textContent = done ? '已複製' : '已選起來'; });
    };
    const flip = (set, key) => { if (set.has(key)) set.delete(key); else set.add(key); };
    // 一個值是不是空的：沒填的字、一個都沒選
    const none = (value) => value === '' || value == null || (Array.isArray(value) && value.length === 0);
    // 多值欄位：可以有好幾個值的欄位
    const multi = (field) => ['many', 'grants'].includes(field.kind);
    let touch = false;
    document.addEventListener('pointerdown', (event) => { touch = event.pointerType === 'touch'; }, true);

    // 公版的頁：照頁面給的欄位、網址和動作畫出查詢區、資料表和面板
    function Start(page) {
        const root = page.root;
        const panel = page.panel;
        const main = document.getElementById('main');
        const urls = page.urls;
        // 每一頁都有的兩欄：最後修改人員、最後修改時間，先不顯示；頁面自己列了的照頁面的
        const fields = [...page.fields, ...[{ key: 'changed_by', name: '最後修改人員', form: false, off: true }, { key: 'changed_text', name: '最後修改時間', form: false, off: true }].filter((one) => !page.fields.some((each) => each.key === one.key))];
        const denied = (main.dataset.denied || '').split(' ');
        const can = (key) => !denied.includes(key);
        // 存值欄：存的值在哪一欄，查詢用哪一欄（下拉選單照存的值比，輸入框照顯示的字找）
        const vkey = (field) => field.value || field.key;
        const picked = (field) => field.kind === 'pick';
        // 區間：用滑桿查的欄位（例：預算），stops 是滑桿停的每一格
        const ranged = (field) => Boolean(field.stops);
        const qkey = (field) => (picked(field) ? vkey(field) : field.key);
        const listed = fields.filter((one) => one.list !== false);
        const MATCH = fields.some((one) => one.carry);
        const LEAD = MATCH && can('edit') ? 1 : 0;
        // 打開一筆的那一顆：平常是「修改」；只看不改的頁是「查看」
        const Way = (row) => (page.edit !== false && can('edit') && fields.some((one) => one.form !== false && !one.fixed && !one.once && (!one.when || one.when(row))) ? { icon: 'pencil', name: '修改' } : { icon: 'eye', name: '查看' });
        // 下拉選單要列的東西：這一頁沒有要跟站台要的就是空的
        const offer = () => (urls.options ? call(urls.options) : Promise.resolve(null));
        const by = (key) => fields.find((one) => one.key === key);

        main.after(panel);
        main.parentElement.classList.add('sp-host');
        const edge = () => panel.style.setProperty('--sp-top', main.offsetTop + 'px');
        edge();
        const drawer = () => bootstrap.Offcanvas.getOrCreateInstance(panel);

        // 跟站台要資料、送出：連不上或站台沒照格式回是 null
        const call = (url, body) => window.Ask(url, body === undefined ? {} : {
            method: 'POST',
            headers: { RequestVerificationToken: page.token, 'Content-Type': 'application/json' },
            body: JSON.stringify(body)
        }).then((back) => back && back.json()).catch(() => null);
        const lost = () => ({ kind: 'error', message: window.Lost() });

        const saved = (() => { try { return JSON.parse(localStorage.getItem('sp:' + page.kind)) || {}; } catch (error) { return {}; } })();
        const keys = listed.map((one) => one.key);
        const view = {
            query: {}, more: false, len: [10, 25, 50, 100].includes(saved.len) ? saved.len : 10, sort: null, at: 0,
            order: [...(saved.order || []).filter((key) => keys.includes(key)), ...keys.filter((key) => !(saved.order || []).includes(key))],
            hidden: new Set((saved.hidden || listed.filter((one) => one.off).map((one) => one.key)).filter((key) => keys.includes(key))), kept: new Set(saved.kept || []), auto: new Set(), colW: saved.colW || {},
            frozen: new Set(saved.frozen || []), head: saved.head !== false,
            picked: new Map(), drafts: {}, last: 0
        };
        const Keep = () => localStorage.setItem('sp:' + page.kind, JSON.stringify({ len: view.len, order: view.order, hidden: [...view.hidden], kept: [...view.kept], colW: view.colW, frozen: [...view.frozen], head: view.head }));

        let options = {};
        let data = { rows: [], total: 0, skip: 0 };
        let table = null;
        let fresh = false;
        let built = [];
        let noteTimer = 0;
        let queryTimer = 0;
        let editing = null;
        let opener = null;
        let openedId = null;
        let sheet = null;
        let turns = 0;
        let width = 0;
        let watchTimer = 0;

        // 欄位的值：一個欄位在一筆資料上存的值、顯示的字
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
        // 格子裡顯示的字：沒有值寫「—」；超過 6 個字的分成前段和最後幾個字，放不下時省略前段的尾巴、最後幾個字留著
        const Cell = (field, row) => {
            const chars = [...(text(field, row) || field.blank || '—')];
            const words = esc(chars.join(''));
            const tail = Math.min(6, Math.floor(chars.length / 3));
            const inner = chars.length > 6 ? '<span class="sp-cut"><span class="sp-cut-a">' + esc(chars.slice(0, -tail).join('')) + '</span><span class="sp-cut-b">' + esc(chars.slice(-tail).join('')) + '</span></span>' : words;
            const toned = field.warn && field.warn(row) ? '<span class="sp-warn">' + inner + '</span>' : field.mark && field.mark(row) ? Mark(field.mark(row), inner) : inner;
            return field.indent ? '<span style="padding-left:' + (row[field.indent] || 0) * 1.25 + 'em">' + toned + '</span>' : toned;
        };
        // 名稱那一格的寬：這一塊裡最長的名稱；star 是名稱後面會有「*」
        const span = (list, star) => 'calc(' + Math.max(2, ...list.map((one) => Math.ceil([...one.name].reduce((sum, char) => sum + (char.charCodeAt(0) > 255 ? 1 : 0.56), 0) * 10) / 10)) + 'em + ' + (star ? '.75rem' : '0px') + ')';

        // 紀錄的一行：時間、誰、用哪一台裝置、做了什麼；named 是要不要寫出是哪一筆
        const LogLine = (one, named) => '<li class="d-flex flex-wrap column-gap-3 py-1 sp-cap sp-log"><span class="text-nowrap">' + esc(one.created_text) + '</span><span class="text-nowrap sp-log-who">' + esc(one.actor_text) + '</span><span class="sp-log-device" title="' + esc(one.device_text) + '">' + esc(one.device_text) + '</span>' +
            '<span>' + esc(one.action_name + (named ? ' ' + one.target_name : '') + ((one.notes || []).length > 0 ? '：' + one.notes.join('；') : '')) + '</span></li>';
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

        // 可用功能：只列這個角色有的，一個功能一列；上面一顆下拉選單，打名稱找來加。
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
            // 上層：一項的上面每一層，近的在前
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
                list.innerHTML = mine.map(row).join('') || (field.blank ? '<li class="list-group-item sp-cap">' + esc(field.blank) + '</li>' : '');
                adder.hidden = shut();
                adder.Fill(items.map((one) => ({ value: one.value, label: one.label, hint: [where(one), one.page ? '' : pages(one).length + ' 個畫面', owner(one) ? '已經有' : ''].filter(Boolean).join('，') })));
                adder.text.dataset.empty = held.length > 0 ? '加功能' : hold;
                adder.value = '';
            };
            const show = (value) => { const at = list.querySelector('[data-value="' + CSS.escape(value) + '"]'); at.scrollIntoView({ block: 'nearest' }); (at.querySelector('button') || at).focus({ preventScroll: true }); };
            // 整理：上層有了，底下各自的不用再記；沒有那個畫面，它不能按的按鈕也不用記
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

        // 欄位下面的說明：一行小字（可以好幾行），前面空出名稱的寬；沒有說明就拿掉。一行可以是一張表（一列一項，每一項幾格）；bad 是寫錯在哪裡，紅字、前面有圖示
        const Tip = (box, words, bad) => {
            const lines = (Array.isArray(words) ? words : [words || '']).filter((one) => one !== '');
            box.querySelector(':scope > .sp-tip')?.remove();
            box.classList.toggle(box.classList.contains('sp-wide') ? 'flex-sm-wrap' : 'flex-wrap', lines.length > 0);
            if (lines.length > 0) box.insertAdjacentHTML('beforeend', '<div class="sp-tip"><div class="sp-cap' + (bad ? ' sp-warn' : '') + '">' + (bad ? icon('alert') : '') + lines.map((one) => (Array.isArray(one) ? '<table><tbody>' + one.map((cells) => '<tr>' + cells.map((cell) => '<td>' + esc(cell) + '</td>').join('') + '</tr>').join('') + '</tbody></table>' : '<div>' + esc(one) + '</div>')).join('') + '</div></div>');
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

        // 選檔：值是這次新選的檔（檔名和內容），沒換檔是空的一串；按鈕右邊寫檔名，存著的那一個按了就下載；超過 max MB 的不讀，原因寫在 fault
        const Files = (field, id, now) => {
            const box = document.createElement('div');
            box.className = 'sp-file d-flex flex-wrap align-items-center gap-2';
            box.innerHTML = button('btn-outline-secondary', 'upload', now.name ? '換檔案' : '選檔案', 'id="' + id + '"') + '<span class="text-break" role="status"></span><input type="file" class="d-none" tabindex="-1" aria-hidden="true">';
            const [open, said, input] = box.children;
            input.accept = field.accept;
            let held = [];
            const draw = () => { said.innerHTML = held.length > 0 ? esc(held[0].name) : now.name ? '<a href="' + esc(now.href) + '" download>' + esc(now.name) + '</a>' : '<span class="sp-cap">還沒選</span>'; };
            box.fault = '';
            Object.defineProperty(box, 'value', { get: () => [...held], set: (files) => { held = [...(files || [])]; box.fault = ''; draw(); } });
            open.addEventListener('click', () => input.click());
            input.addEventListener('change', (event) => {
                event.stopPropagation();
                const [file] = input.files;
                if (!file) return;
                input.value = '';
                const over = file.size > field.max * 1048576;
                const reader = new FileReader();
                reader.addEventListener('loadend', () => {
                    held = [{ name: file.name, content: String(reader.result || '').split(',')[1] || '' }];
                    box.fault = over ? '檔案最大 ' + field.max + ' MB' : reader.error ? '這個檔案讀不到，再選一次' : '';
                    draw();
                    box.dispatchEvent(new CustomEvent('change', { bubbles: true }));
                });
                reader.readAsDataURL(over ? new Blob([]) : file);
            });
            draw();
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
                const seat = { add: held.length - 1, up: at - 1, down: at + 1, drop: Math.min(at, held.length - 1), open: at }[hit.dataset.row];
                const line = list.children[seat];
                ((hit.dataset.row === 'add' && line.querySelector('.sp-row-body input')) || (line && line.querySelector('.sp-row-open')) || box.querySelector('[data-row="add"]')).focus({ preventScroll: true });
            });
            box.value = values;
            return box;
        };

        // 滑桿：一條上面兩個圓鈕，選從哪一格到哪一格；值是「從,到」兩格的位置，整條都選是空的
        const Range = (field, id) => {
            const last = field.stops.length - 1;
            const box = document.createElement('div');
            box.className = 'sp-range';
            box.innerHTML = '<span class="sp-cap" role="status"></span><div>' + ['最少', '最多'].map((end, at) => '<input type="range" class="form-range" id="' + (at === 0 ? id : id + '-to') + '" min="0" max="' + last + '" step="1" aria-label="' + esc(field.name + end) + '">').join('') + '</div>';
            const [low, high] = box.querySelectorAll('input');
            const ends = () => [Number(low.value), Number(high.value)];
            const draw = () => {
                const [from, to] = ends();
                box.firstElementChild.textContent = from === 0 && to === last ? '全部' : to === last ? field.stops[from].label + '以上' : from === 0 ? field.stops[to].label + '以內' : field.stops[from].label + '到 ' + field.stops[to].label;
                box.style.setProperty('--sp-from', from / last * 100 + '%');
                box.style.setProperty('--sp-to', to / last * 100 + '%');
                [low, high].forEach((one) => one.setAttribute('aria-valuetext', field.stops[one.value].label));
            };
            box.addEventListener('input', (event) => {
                if (event.target === low) low.value = Math.min(Number(low.value), Number(high.value) - 1);
                else high.value = Math.max(Number(high.value), Number(low.value) + 1);
                draw();
            });
            Object.defineProperty(box, 'value', {
                get: () => { const [from, to] = ends(); return from === 0 && to === last ? '' : from + ',' + to; },
                set: (text) => { const [from, to] = text ? String(text).split(',') : [0, last]; low.value = from; high.value = to; draw(); }
            });
            box.value = '';
            return box;
        };

        // 一組「名稱：控制項」。as 是 pick 用站台共用的下拉選單（act、find 是打字那一列的字、打字格的提示字，search 是下拉本身就是輸入框），many 是可以選好幾個，grants 是可用功能，range 是滑桿，switch 是開關，secret 是不顯示的密碼，rows 是好幾列，file 是選一個檔（now 是存著的那一個），area 是好幾行的輸入框，fixed 是只顯示的字，其他是一行的輸入框
        const pair = (field, key, id, value, items, more) => {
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
                more.as === 'range' ? Range(field, id) : more.as === 'rows' ? Rows(field, id, value) : more.as === 'file' ? Files(field, id, more.now) : document.createElement(more.as === 'pick' ? 'combo-field' : more.as === 'moment' ? 'date-time-field' : more.as === 'area' ? 'textarea' : 'input');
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
                one.setAttribute('empty', more.hold || field.none || '');
                one.setAttribute('value', value);
            }
            box.append(one);
            Tip(box, more.tip);
            return box;
        };
        // 一塊區域裡每一個控制項現在的值：好幾個值的是一串，開關是開或關，其他是字
        const read = (area) => [...area.querySelectorAll('[data-key]')].reduce((all, one) => ({ ...all, [one.dataset.key]: Array.isArray(one.value) || typeof one.value === 'boolean' ? one.value : String(one.value || '').trim() }), {});

        // 現在的查詢條件：輸入框、打關鍵字的下拉是包含打的字（數字的欄位只留數字），下拉選單是一樣，滑桿是從哪個數到哪個數
        const cut = (one, at) => one.stops[view.query[one.key].split(',')[at]].value;
        const ends = (key, at) => Object.fromEntries(listed.filter((one) => ranged(one) && !none(view.query[one.key]) && cut(one, at) != null).map((one) => [one[key], String(cut(one, at))]));
        const terms = () => ({
            has: Object.fromEntries(listed.filter((one) => !picked(one) && !ranged(one) && !none(view.query[one.key])).map((one) => [one.key, one.kind === 'count' ? view.query[one.key].replace(/\D/g, '') || view.query[one.key] : view.query[one.key]])),
            is: Object.fromEntries(listed.filter((one) => picked(one) && !none(view.query[vkey(one)])).map((one) => [vkey(one), view.query[vkey(one)]])),
            least: ends('high', 0),
            most: ends('low', 1)
        });
        const asking = () => listed.some((one) => !none(view.query[qkey(one)]));

        // 要一頁：跟站台要畫面上那一頁，seek 是剛存好的那一筆，有的話要它所在的那一頁
        async function Fetch(seek) {
            const got = await call(urls.list, { kind: page.kind, start: view.at * view.len, length: view.len, sort: view.sort ? view.sort.key : null, desc: Boolean(view.sort && view.sort.desc), ...terms(), seek: seek ? String(seek) : null });
            clearTimeout(watchTimer);
            if (page.watch === true) watchTimer = setTimeout(Beat, 15000);
            if (!got) { Note(view.lost, null, 'sp-warn'); return true; }
            if ((document.getElementById('note') || {}).textContent === lost.message) Note('');
            data = got;
            view.at = Math.floor(got.skip / view.len);
            if (typeof page.watch === 'function' && got.rows.some(page.watch)) watchTimer = setTimeout(Beat, 15000);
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
            if (table.page.info().start !== data.skip) { Grid(); return; }
            fresh = true;
            table.draw(false);
        }
        // 載入：要資料、畫資料表
        async function Load(seek) {
            const seen = await Fetch(seek);
            Grid();
            typedFind.forEach((one) => Near(one, data.rows));
            return seen;
        }
        const typedFind = listed.filter((one) => !picked(one) && !ranged(one) && !one.word);
        // 查詢區選項：下拉第一項是「全部」，固定幾個值的、有 word 的列給的選項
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

        // 外框：畫查詢區、資料表的外框
        function Show() {
            root.innerHTML =
                '<form id="query" class="card mb-3" autocomplete="off" aria-labelledby="queryName" style="--sp-name:' + span(listed, false) + '">' +
                    '<div class="card-header d-flex flex-wrap align-items-center gap-3 sp-head"><h1 id="queryName" class="fs-body fw-semibold m-0 text-nowrap">查詢' + page.one + '</h1>' + (page.add === false || !can('add') ? '' : button('btn-primary', 'plus', '新增', 'id="add"')) +
                        '<button type="button" id="moreBtn" class="btn btn-outline-secondary dropdown-toggle text-nowrap ms-auto" aria-controls="qMore"></button></div>' +
                    '<div class="card-body">' +
                    '<div id="qMain" class="row row-cols-1 row-cols-md-2 row-cols-xl-4 g-2"></div>' +
                    '<div id="qMore" class="row row-cols-1 row-cols-md-2 row-cols-xl-4 g-2 mt-0"></div>' +
                    '<div class="d-flex justify-content-end mt-3">' +
                    '<button type="button" id="clear" class="btn btn-outline-secondary text-nowrap">清除條件</button></div>' +
                '</div></form>' +
                '<section id="gridBox" class="card" aria-labelledby="listName">' +
                    '<div class="card-header d-flex flex-wrap align-items-center gap-2 sp-head"><h2 id="listName" class="fs-body fw-semibold m-0 me-2">' + page.one + '清單</h2>' +
                        '<span id="bulk"></span><span id="note" class="me-auto d-flex align-items-center gap-2" role="status"></span>' +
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

            const len = document.createElement('combo-field');
            len.id = 'len';
            len.setAttribute('label', '每頁筆數');
            len.setAttribute('fid', 'lenPick');
            len.setAttribute('empty', '');
            len.Fill([10, 25, 50, 100].map((one) => ({ value: String(one), label: String(one) })));
            len.value = String(view.len);
            document.getElementById('lenBox').append(len);

            listed.forEach((one) => {
                const more = { hold: '全部', as: ranged(one) ? 'range' : 'pick', search: true, find: '搜尋' + one.name, create: !picked(one), act: picked(one) ? '' : '找「{}」' };
                document.getElementById('qMain').append(pair(one, qkey(one), 'q-' + one.key, '', queryItems(one), more));
            });
            Arrange();
            document.getElementById('moreBtn').hidden = listed.length <= ROW;
            bootstrap.Dropdown.getOrCreateInstance(document.getElementById('tools'), { popperConfig: (base) => ({ ...base, strategy: 'fixed' }) });
            Cols();
        }

        // 查詢項目的先後：跟資料表的欄位一樣，前 4 個一直看得到，其他的收在「更多條件」
        function Arrange() {
            view.order.map(by).forEach((one, at) => document.getElementById(at < ROW ? 'qMain' : 'qMore').append(root.querySelector('#query .sp-pair[data-field="' + qkey(one) + '"]')));
            More();
        }

        // 「更多條件」：收著時寫收起來的條件填了幾個；沒有填任何條件時「清除條件」不能按
        function More() {
            const filled = view.order.slice(ROW).map(by).filter((one) => !none(view.query[qkey(one)])).length;
            document.getElementById('qMore').hidden = !view.more;
            const btn = document.getElementById('moreBtn');
            btn.textContent = view.more ? '收起條件' : '更多條件' + (filled > 0 ? '（已填 ' + filled + ' 個）' : '');
            btn.setAttribute('aria-expanded', String(view.more));
            document.getElementById('clear').disabled = !asking();
        }

        // 查詢：照查詢區現在填的條件從第一頁查，勾起來的取消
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

        // 資料表：畫資料表，畫面窄到放不下時照 pri 一欄一欄藏，凍結的、使用者勾出來的不藏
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
                displayStart: data.skip,
                order: built,
                columns: [
                    ...(LEAD === 0 ? [] : [{
                        title: '', data: null, orderable: false, className: 'sp-fz sp-pick', width: '2.75rem',
                        render: (cell, type, row) => '<label class="sp-tick"><input type="checkbox" class="form-check-input" data-pick aria-label="勾選 ' + esc(row[page.name]) + '"' + (view.picked.has(row.id) ? ' checked' : '') + '></label>'
                    }]),
                    ...cols.map((one, at) => ({
                        title: esc(one.name), data: null, type: 'string',
                        className: [at < frozen ? 'sp-fz' : '', at === frozen - 1 ? 'sp-fz-end' : ''].join(' ').trim(),
                        render: (cell, type, row) => (type === 'display' ? Cell(one, row) : text(one, row))
                    })),
                    { title: '操作', data: null, orderable: false, className: 'sp-act', width: '6rem', render: (none, type, row) => button('btn-sm btn-outline-secondary', Way(row).icon, Way(row).name, 'data-act="edit"') }
                ],
                layout: { topStart: null, topEnd: null, bottomStart: null, bottomEnd: { paging: { type: 'simple_numbers' } } },
                language: { zeroRecords: blank, emptyTable: blank, paginate: { previous: icon('left'), next: icon('right') }, aria: { orderable: '：按了照這一欄排', orderableReverse: '：按了反過來排', orderableRemove: '：按了不照這一欄排', paginate: { previous: '上一頁', next: '下一頁', number: '第 ' } } },
                createdRow: (line, row) => { line.dataset.id = row.id; line.classList.toggle('sp-on', Boolean(editing) && editing.id === row.id); line.classList.toggle('sp-last', row.id === view.last); }
            });
            const wrap = document.createElement('div');
            wrap.className = 'sp-scroll';
            document.getElementById('grid').before(wrap);
            wrap.append(document.getElementById('grid'));
            if (LEAD === 1) {
                const first = table.column(0).header();
                first.querySelector('.dt-column-title').innerHTML = '<label class="sp-tick"><input type="checkbox" class="form-check-input" id="pickAll" aria-label="這一頁全選"></label>';
                first.removeAttribute('aria-label');
            }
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

        // 凍結：凍結的欄位各自貼在左邊第幾 px
        function Stick() {
            const grid = document.getElementById('grid');
            const wrap = grid.parentElement;
            const room = main.clientHeight - (wrap.getBoundingClientRect().top - main.getBoundingClientRect().top + main.scrollTop) - 72;
            wrap.style.maxHeight = view.head && room >= 320 ? room + 'px' : '';
            Size();
            document.getElementById('tally').textContent = data.total === 0 ? '共 0 筆' : '第 ' + (data.skip + 1) + ' 到 ' + (data.skip + data.rows.length) + ' 筆，共 ' + data.total + ' 筆';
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

        const ruler = document.createElement('canvas').getContext('2d');
        // 合適欄寬：一欄照表頭和格子裡的字算出放得下的寬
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
            grid.style.width = 'max(100%, ' + (sum + 44 * LEAD + 96) + 'px)';
            // 欄寬寫在表頭和 colgroup 兩個地方：資料表有 colgroup 時以它為準
            const each = (at) => (at < LEAD ? '44px' : at - LEAD < cols.length ? view.colW[cols[at - LEAD].key] + 'px' : '');
            ['thead th', 'colgroup col'].forEach((pick) => grid.querySelectorAll(pick).forEach((one, at) => { one.style.width = each(at); }));
        }
        // 把每一欄現在的寬記下來：第一次調寬時，其他欄留在原本的寬
        function Pin() {
            document.querySelectorAll('#grid thead th[data-key]').forEach((head) => { view.colW[head.dataset.key] = view.colW[head.dataset.key] || head.offsetWidth; });
        }

        // 資料表上面那一行：寫剛才做了什麼；能復原的後面有「復原」，過了時間就收掉
        function Note(words, undo, look) {
            const note = document.getElementById('note');
            clearTimeout(noteTimer);
            note.innerHTML = '<span class="' + (look || 'sp-done') + '">' + esc(words) + '</span>' + (undo ? '<button type="button" class="btn btn-link p-0">復原</button>' : '');
            if (undo) {
                note.querySelector('button').addEventListener('click', undo);
                noteTimer = setTimeout(() => note.querySelector('button')?.remove(), Number(document.body.dataset.undo) * 1000);
            }
        }

        // 存完：那一筆捲到看得到的地方
        function Land(id) {
            const line = document.querySelector('#grid tr[data-id="' + id + '"]');
            if (!line) return;
            const wrap = document.getElementById('grid').parentElement;
            const head = document.querySelector('#grid thead').offsetHeight;
            const inWrap = [line.getBoundingClientRect(), wrap.getBoundingClientRect()];
            wrap.scrollTop += Math.min(inWrap[0].top - inWrap[1].top - head, 0) + Math.max(inWrap[0].bottom - inWrap[1].bottom, 0);
            const inMain = [line.getBoundingClientRect(), main.getBoundingClientRect()];
            main.scrollTop += Math.min(inMain[0].top - inMain[1].top - 8, 0) + Math.max(inMain[0].bottom - inMain[1].bottom + 8, 0);
        }

        // 寫好之後：選項重要一次、資料表換到那一筆所在的那一頁、那一筆有底色；資料表上面寫做了什麼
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

        // 新增時一起多做了一件事（例：儲存並辦好）：資料表停在新的那一筆，面板換成那一筆，最上面那一列寫做出了什麼
        async function Made(answer) {
            const from = opener;
            Leave(true);
            view.last = answer.id;
            await Refresh();
            await Load(answer.id);
            Land(answer.id);
            const now = await Now(answer.id);
            if (!now) { Shut(true); Note(answer.message); return; }
            Open(now);
            opener = from;
            await sheet.form.Told(answer);
        }

        // 離開面板裡現在的東西：改過還沒存的和打開時看到的一起留著，資料表上面寫再打開會在（next 是接著打開的那一筆，同一筆就不寫）；修改中的那一列不再有底色
        const LEFT = '還沒儲存，再打開會在';
        function Leave(done, next) {
            if (sheet && sheet.key) {
                const typed = read(sheet.form);
                const kept = !done && JSON.stringify(typed) !== sheet.start;
                if (kept) view.drafts[sheet.key] = { typed, was: sheet.was }; else delete view.drafts[sheet.key];
                if (kept && sheet.key !== next) Note(LEFT, null, 'sp-cap');
            }
            sheet = null;
            editing = null;
            document.querySelectorAll('#grid tr.sp-on').forEach((one) => one.classList.remove('sp-on'));
        }

        // 收起面板：收起右邊的面板
        function Shut(done) {
            Leave(done);
            drawer().hide();
        }

        panel.addEventListener('hide.bs.offcanvas', (event) => {
            const inside = event.target.contains(document.activeElement);
            Leave();
            const same = document.querySelector('#grid tr[data-id="' + openedId + '"] [data-act="edit"]');
            if (inside) (opener && opener.isConnected ? opener : same || main).focus({ preventScroll: true });
        });

        let outside = false;
        const beyond = (event) => panel.classList.contains('show') && !event.composedPath().some((one) => one === panel || one.classList?.contains('modal'));
        document.addEventListener('pointerdown', (event) => { outside = beyond(event); }, true);
        document.addEventListener('click', (event) => {
            if (!outside || event.detail === 0 || !beyond(event)) return;
            const seen = turns;
            setTimeout(() => {
                if (turns !== seen || !panel.classList.contains('show')) return;
                Shut();
            });
        }, true);

        // 焦點回去：面板收起、資料表重畫之後，焦點回到那一筆的「修改」
        const Back = (id) => document.querySelector('#grid tr[data-id="' + id + '"] [data-act="edit"]')?.focus({ preventScroll: true });

        // 打開面板：把一樣東西放進面板、打開面板，查詢區和資料表不動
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
            const key = many ? '' : row ? String(row.id) : 'new';
            Leave(false, key);
            if (view.drafts[key] && document.getElementById('note').textContent === LEFT) Note('');
            editing = row;
            openedId = row && !many ? row.id : null;
            const form = Form(row, many);
            Slide(form, many ? '一次改 ' + many.length + ' 筆' : row ? Way(row).name + ' ' + row[page.name] : '新增' + page.one, from);
            // start 是現在的值，was 是這個人打開時看到的值：填到一半再打開的，是上一次打開的那時候
            const draft = view.drafts[key];
            const start = read(form);
            sheet = { form, key, start: JSON.stringify(start), was: draft ? draft.was : start };
            if (draft) form.Draft(draft.typed, start);
            document.querySelectorAll('#grid tbody tr').forEach((one) => one.classList.toggle('sp-on', row !== null && one.dataset.id === String(row.id)));
            (touch ? panel : panel.querySelector('.sp-fields input, .sp-fields textarea, .sp-fields button') || panel).focus({ preventScroll: true });
        }

        // 打開這一頁的紀錄：新的在上面，刪掉的那幾筆也在；一次只拿一頁（20 筆），最上面那一列右邊是「關閉」，底下照操作人員、操作對象查，最下面是第幾筆到第幾筆、共幾筆和換頁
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
                    '<nav aria-label="紀錄換頁"><ul class="pagination m-0"></ul></nav></div>';
            const query = box.querySelector('.sp-log-query');
            [{ key: 'actor_text', name: '操作人員' }, { key: 'target_name', name: '操作對象' }].forEach((one) => query.append(pair(one, one.key, 'log-' + one.key, '', [{ value: '', label: '全部' }],
                { hold: '全部', as: 'pick', search: true, find: '搜尋' + one.name, create: true, act: '找「{}」' })));
            // 紀錄選項：下拉列這幾筆紀錄在這一格的值，同一個值只列一次
            const near = (key, rows) => {
                const pick = query.querySelector('[data-key="' + key + '"]');
                pick.Fill([{ value: '', label: '全部' }, ...[...new Set([...rows.map((row) => String(row[key] ?? '').trim()), pick.value].filter((text) => text !== ''))].map((text) => ({ value: text, label: text }))]);
            };
            let at = 0;
            let total = 0;
            let timer = 0;
            // 頁碼：most 是最多幾格，放不下的寫「…」，第 1 頁和最後一頁一直在
            const seats = (count, most) => {
                const edge = most - 3;
                const side = (most - 5) / 2;
                const line = (from, to) => Array.from({ length: to - from + 1 }, (none, step) => from + step);
                return count <= most ? line(0, count - 1) : at < edge ? [...line(0, edge), null, count - 1] : at >= count - edge ? [0, null, ...line(count - 1 - edge, count - 1)] : [0, null, ...line(at - side, at + side), null, count - 1];
            };
            // 換頁的按鈕：先照 7 格畫，超出面板就照 5 格畫
            const turnPage = () => {
                const count = Math.max(Math.ceil(total / LOG_PAGE), 1);
                const list = box.querySelector('.pagination');
                const step = (to, inner, name) => '<li class="page-item' + (to === at ? ' active' : '') + '"><button type="button" class="page-link" data-go="' + to + '" aria-label="' + name + '"' + (to === at ? ' aria-current="page"' : '') + (to < 0 || to >= count ? ' disabled' : '') + '>' + inner + '</button></li>';
                [7, 5].some((most) => {
                    list.innerHTML = step(at - 1, icon('left'), '上一頁') + seats(count, most).map((one) => (one === null ? '<li class="page-item disabled"><span class="page-link">…</span></li>' : step(one, one + 1, '第 ' + (one + 1) + ' 頁'))).join('') + step(at + 1, icon('right'), '下一頁');
                    return list.scrollWidth <= list.closest('.sp-form-foot').clientWidth - 32;
                });
            };
            // 畫紀錄：照現在的條件拿第 at 頁畫出來
            const draw = async () => {
                const got = (await call(urls.log, { kind: page.kind, ...read(query), skip: at * LOG_PAGE, take: LOG_PAGE })) || { rows: [], total: 0 };
                ['actor_text', 'target_name'].forEach((key) => near(key, got.rows));
                box.querySelector('ul.list-unstyled').innerHTML = LogLines(got.rows, true);
                box.querySelector('.sp-groups').scrollTop = 0;
                box.querySelector('.sp-log-tally').textContent = got.total === 0 ? '共 0 筆' : '第 ' + (at * LOG_PAGE + 1) + ' 到 ' + (at * LOG_PAGE + got.rows.length) + ' 筆，共 ' + got.total + ' 筆';
                total = got.total;
                turnPage();
            };
            // 打字查紀錄：條件一選就從第一頁查，打字停 300 毫秒後換下拉選項，注音選字時不換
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
                if (go && Number(go.dataset.go) !== at) { at = Number(go.dataset.go); draw(); }
                if (event.target.closest('[data-act="close"]')) Shut();
            });
            draw();
            Slide(box, page.one + '的紀錄', document.getElementById('tools'));
            box.querySelector('[data-act="close"]').focus({ preventScroll: true });
        }

        // 表單：row 是要修改的那一筆，新增時是 null；many 是要一起改的那幾筆。最上面是名稱和按鈕，中間是欄位（一列 2 組），最下面是紅字的動作
        function Form(row, many) {
            const inputs = (row && !can('edit') ? fields.map((one) => (one.fixed ? one : { ...one, fixed: true, shut: one.kind === 'grants', need: false, tip: '' })) : fields).filter((one) => one.form !== false && (!one.when || one.when(row)) && (many ? one.carry && !one.once : one.once ? !row : !one.fixed || row || one.live));
            const typedIn = inputs.filter((one) => !one.fixed);
            const stored = typedIn.filter((one) => one.store !== false);
            // 一個欄位空著的值：好幾個值的是空的一串，開關是關著，其他是空的字
            const bare = (one) => (multi(one) || ['rows', 'file'].includes(one.kind) ? [] : one.kind === 'switch' ? false : '');
            const start = typedIn.reduce((all, one) => ({ ...all, [vkey(one)]: !many && row && !['secret', 'file'].includes(one.kind) ? raw(one, row) : !many && !row && one.first !== undefined ? one.first : bare(one) }), {});
            // 顯示的字：只顯示的欄位寫的字
            const shownText = (one, typed) => (one.live ? one.live(typed, row) : text(one, row));
            const tipOf = (one, typed) => (typeof one.tip === 'function' ? one.tip(options, typed, row) : one.tip);
            const keep = [{ value: '', label: '不改', hint: '' }];
            // 選項：一個欄位在表單現在的值底下的選項，改很多筆時第一項是「不改」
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
            // 放在下面：紅字的動作（停用、刪除）在最下面那一列，其他在最上面
            const atFoot = (one) => !one.look;
            const actButton = (one) => button(one.look || 'btn-outline-danger', one.icon, one.name, 'data-act="act" data-does="' + one.key + '" data-at="' + acts.indexOf(one) + '"');
            form.innerHTML =
                '<div class="flex-shrink-0 d-grid sp-form-top"><div class="offcanvas-header flex-shrink-0 py-2 border-bottom flex-wrap justify-content-end gap-2 sp-form-head"><div class="flex-fill d-flex flex-wrap align-items-center column-gap-2"><h2 class="fs-body fw-semibold m-0">' + (many ? '一次改 ' + many.length + ' 筆' : row ? Way(row).name + ' ' + esc(title) : '新增' + page.one) + '</h2>' +
                    '<span class="sp-flag me-auto" role="status"></span></div>' +
                    (many || !MATCH || typedIn.length === 0 ? '' : '<div class="d-flex align-items-center gap-2 sp-ref"><label class="text-nowrap" for="refPick">對照</label>' + button('btn-outline-secondary', 'copy', '帶入', 'data-act="carry" hidden') + '</div>') +
                    '<span class="d-flex flex-wrap justify-content-end gap-2">' + acts.filter((one) => !atFoot(one)).map(actButton).join('') +
                    '<span class="d-flex gap-2">' +
                        '<button type="button" class="btn btn-outline-secondary" data-act="cancel">' + (typedIn.length > 0 ? '取消' : '關閉') + '</button>' +
                        (!row && !many && page.both && can(page.both.key) ? button('btn-outline-secondary', page.both.icon, page.both.name, 'data-act="both"') : '') +
                        (typedIn.length > 0 ? '<button type="submit" class="btn btn-primary d-inline-flex align-items-center gap-1 text-nowrap">' + icon('save') + '<span>' + (many ? '改這 ' + many.length + ' 筆' : '儲存') + '</span></button>' : '') +
                    '</span></span>' +
                '</div>' +
                '<div class="offcanvas-header z-1 bg-body py-2 border-bottom d-none flex-wrap gap-2 sp-form-head sp-form-ask"></div></div>' +
                '<div class="offcanvas-body sp-groups"></div>' +
                (acts.some(atFoot) ? '<div class="flex-shrink-0 border-top px-3 py-2 d-flex flex-wrap align-items-center gap-2 sp-form-foot">' +
                    acts.filter(atFoot).map(actButton).join('') +
                    '<span class="sp-flag me-auto" role="status"></span>' +
                '</div>' +
                '<div class="flex-shrink-0 border-top px-3 py-2 d-none flex-wrap align-items-center gap-2 sp-form-ask"></div>' : '');
            const [top, body, foot, askLow] = form.children;
            const [head, askTop] = top.children;
            if (many) {
                const lead = document.createElement('div');
                lead.className = 'sp-lead';
                lead.innerHTML = '<p class="m-0 fw-medium">' + esc(many.slice(0, 5).map((one) => one[page.name]).join('、') + (many.length > 5 ? ' 等 ' + many.length + ' 筆' : '')) + '</p>' +
                    '<p class="m-0">要改哪個欄位就填哪個，填了的會寫進這 ' + many.length + ' 筆；寫「不改」的欄位，每一筆都維持原本的值</p>';
                body.append(lead);
            }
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
                const as = one.fixed && !one.shut ? 'fixed' : ['pick', 'many', 'grants', 'switch', 'secret', 'rows', 'moment', 'file'].includes(one.kind) ? one.kind : one.lines ? 'area' : '';
                const box = pair(many ? { ...one, blank: '' } : one, vkey(one), 'f-' + one.key, one.shut ? raw(one, row) : one.fixed ? shownText(one, start) : start[vkey(one)], (one.fixed && !one.shut) || as === 'rows' ? [] : offered(one, start),
                    { hold: many ? '不改' : as === 'many' ? '加一個' : as === 'grants' ? '加功能' : as === 'pick' ? '選一個' : as === 'secret' ? (row && row[one.has] ? '已設定，要更換才填' : '') : one.hold || '', create: one.create && !many, as, need: one.need && !many, tip: many ? '' : tipOf(one, start), warn: Boolean(one.fixed && one.warn && row && one.warn(row)), mark: one.fixed && one.mark && row ? one.mark(row) : '', now: { name: row ? text(one, row) : '', href: row && one.href ? one.href(row) : '' } });
                if (one.shut) box.querySelector('.sp-grants').Lock(true);
                const cell = document.createElement('div');
                cell.className = 'col d-flex flex-column flex-md-row gap-1 gap-md-3' + (one.wide || as === 'rows' ? ' w-100' : '');
                const other = document.createElement('div');
                other.className = 'col d-none align-items-center gap-2 sp-ref-val';
                other.innerHTML = '<span class="sp-name d-md-none"></span><span class="text-truncate" data-ref="' + one.key + '"></span>';
                box.classList.add('align-self-md-start');
                cell.append(box, other);
                set.lastElementChild.append(cell);
            });
            // 哪裡不對：選的檔不能放上去的原因；可以放是空的字
            const faultOf = (one) => (one.kind === 'file' ? form.querySelector('[data-key="' + vkey(one) + '"]').fault || (one.wrong ? one.wrong() : '') : '');
            // 表單裡的值一改：照表單算的那幾格、照表單給的說明跟著換；選的檔不對，說明換成原因
            const follow = () => {
                const typed = read(form);
                inputs.filter((one) => one.fixed && one.live).forEach((one) => { form.querySelector('#f-' + one.key).textContent = one.live(typed, row) || '—'; });
                inputs.filter((one) => (typeof one.tip === 'function' || (one.kind === 'file' && !one.fixed)) && !many).forEach((one) => {
                    const fault = one.fixed ? '' : faultOf(one);
                    const at = form.querySelector('.sp-pair[data-field="' + vkey(one) + '"]');
                    at.classList.toggle('sp-wrong', fault !== '');
                    Tip(at, fault || tipOf(one, typed), fault !== '');
                });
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
            if (row && !many) {
                const log = document.createElement('fieldset');
                log.className = 'sp-group';
                log.innerHTML = '<legend>紀錄</legend><ul class="list-unstyled m-0"></ul>' +
                    '<div class="d-flex align-items-center gap-2 sp-cap sp-log-more d-none"><span></span><button type="button" class="btn btn-link p-0">更早的紀錄</button></div>';
                const list = log.querySelector('ul');
                const more = async () => {
                    const got = (await call(urls.log, { kind: page.kind, target_no: String(row[page.no]), skip: list.querySelectorAll('.sp-log').length, take: LOG_FEW })) || { rows: [], total: 0 };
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

            form.Draft = (values, origin) => {
                put(values);
                const strip = document.createElement('div');
                strip.className = 'sp-draft d-flex align-items-center gap-2';
                strip.innerHTML = '<span>這是上次沒存的內容</span><button type="button" class="btn btn-link p-0">還原</button>';
                strip.querySelector('button').addEventListener('click', () => { put(origin); sheet.was = origin; strip.remove(); });
                body.prepend(strip);
            };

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
                ref.toggleAttribute('finder', true);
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
                        if (got) offer(got.rows);
                    }, 300);
                });
                ref.addEventListener('change', (event) => {
                    event.stopPropagation();
                    const on = Boolean(other());
                    form.classList.toggle('sp-refon', on);
                    form.querySelector('[data-act="carry"]').hidden = !on;
                    form.querySelectorAll('.sp-fields').forEach((one) => one.classList.toggle('row-cols-lg-2', !on));
                    form.querySelectorAll('.sp-ref-val').forEach((one) => { one.classList.toggle('d-none', !on); one.classList.toggle('d-flex', on); });
                    form.querySelectorAll('[data-ref]').forEach((one) => {
                        const words = other() ? text(by(one.dataset.ref), other()) || '—' : '';
                        one.textContent = words;
                        one.title = words;
                    });
                });
            }

            // 缺的欄位：面板最上面那一列列出還有紅框的欄位名稱，都沒有了就清掉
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
            // 存不了的原因：太長的字寫是哪一格，其他的照站台回的
            const why = (answer) => (answer.faults || []).map((one) => {
                const field = stored.find((each) => vkey(each) === one.field);
                const most = one.message.match(/最多 (\d+) 個字$/);
                return field && most ? field.name + (field.need ? '要 1–' : '最多 ') + most[1] + ' 個字' : one.message;
            }).filter((one, index, all) => all.indexOf(one) === index).join('；') || answer.message;
            // 要存的一筆：每一格的值；選了檔的那一格是檔名和內容，沒選的不送
            const packed = (typed, held) => Object.assign({}, ...held.map((one) => (one.kind === 'file' ? typed[vkey(one)].map((file) => ({ [one.key]: file.name, content: file.content }))[0] : { [vkey(one)]: typed[vkey(one)] })));
            // 打開時看到的：有好幾個值的欄位（例：負責人）時一起送，資料庫只動改過的那幾個，別人剛加的還在
            const seen = (held, rows) => (held.some(multi) ? { was: rows.map((one) => ({ id: one.id, ...Object.fromEntries(held.filter((field) => field.kind !== 'file').map((field) => [vkey(field), one[vkey(field)]])) })) } : {});
            // 對這一筆做一件事（keep 的先存表單）：做不成，原因寫在那顆按鈕所在的那一列
            const run = async (act, more) => {
                const typed = read(form);
                if (act.keep && JSON.stringify(typed) !== sheet.start) {
                    const kept = (await call(urls.save, { kind: page.kind, rows: [{ id: row.id, ...packed(typed, stored) }], ...seen(stored, [{ id: row.id, ...sheet.was }]) })) || lost();
                    if (kept.kind !== 'success') { turn(false, atFoot(act)); flag(why(kept), 'sp-warn', null, atFoot(act)); return null; }
                    sheet.start = JSON.stringify(typed);
                    sheet.was = typed;
                }
                const answer = (await call(urls.act[act.key], { kind: page.kind, id: String(row.id), ...more })) || lost();
                if (answer.kind !== 'success') { turn(false, atFoot(act)); flag(answer.message, 'sp-warn', null, atFoot(act)); return null; }
                return answer;
            };
            // 做成了：面板收起、資料表停在那一筆；能復原的，資料表上面多一顆「復原」，按了就回來
            const finish = async (act, answer) => {
                view.picked.delete(row.id);
                if (act.stay) { await Stay(row.id, answer.message); return; }
                Shut(true);
                await Done(act.gone ? 0 : row.id, answer.message, act.type === 'undo' ? async () => {
                    const back = (await call(urls.act.restore, { kind: page.kind, id: String(row.id) })) || lost();
                    if (back.kind !== 'success') { Note(back.message, null, 'sp-warn'); return; }
                    await Done(row.id, back.message);
                } : null);
            };
            // 做成了、發了一條連結的（例：設定連結）：連結寫在這一列，旁邊「複製」和到期時間，按「關閉」才收起面板；沒有連結的照常收起
            const done = async (act, answer) => {
                const ask = atFoot(act) ? askLow : askTop;
                if (answer.made && page.made) {
                    ask.innerHTML = '<span class="sp-done">' + esc(answer.message) + '</span>' +
                        '<span class="d-flex gap-2 ms-auto"><button type="button" class="btn btn-outline-secondary" data-ask="no">關閉</button>' +
                        '<a class="btn btn-outline-secondary text-nowrap" href="' + esc(page.made.href + '#id=' + encodeURIComponent(answer.made)) + '">' + esc(page.made.name) + '</a></span>';
                    turn(true, atFoot(act));
                    ask.querySelector('[data-ask="no"]').addEventListener('click', () => finish({ ...act, stay: false }, answer));
                    ask.querySelector('a').focus();
                    return;
                }
                if (!answer.link) { await finish(act, answer); return; }
                ask.innerHTML = '<span class="text-nowrap">' + esc(answer.label) + '</span><code class="fs-body user-select-all text-break">' + esc(answer.link) + '</code>' +
                    button('btn-outline-secondary', 'copy', '複製', 'data-ask="copy"') + '<span class="sp-cap me-auto">' + esc(answer.until + ' 前有效，只能用一次') + '</span>' +
                    '<button type="button" class="btn btn-outline-secondary" data-ask="no">關閉</button>';
                turn(true, atFoot(act));
                ask.querySelector('[data-ask="copy"]').addEventListener('click', (click) => copyText(ask.querySelector('code'), click.currentTarget.lastElementChild));
                ask.querySelector('[data-ask="no"]').addEventListener('click', () => finish(act, answer));
                ask.querySelector('[data-ask="copy"]').focus();
            };
            const ways = {
                go: async (act) => { const answer = await run(act, {}); if (answer) await done(act, answer); },
                undo: async (act) => { const answer = await run(act, {}); if (answer) await finish(act, answer); },
                sure: (act) => {
                    const ask = atFoot(act) ? askLow : askTop;
                    const swap = (on) => turn(on, atFoot(act));
                    ask.innerHTML = '<span>' + esc(act.name + ' ' + title + '：' + act.warn) + '</span>' +
                        '<span class="d-flex gap-2 ms-auto"><button type="button" class="btn btn-outline-secondary" data-ask="no">取消</button>' + button('btn-primary', act.icon, act.name, 'data-ask="yes"') + '</span>';
                    swap(true);
                    ask.querySelector('[data-ask="no"]').addEventListener('click', () => swap(false));
                    ask.querySelector('[data-ask="yes"]').addEventListener('click', async () => { const answer = await run(act, {}); if (answer) await done(act, answer); });
                    ask.querySelector('[data-ask="no"]').focus();
                },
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
                }
            };

            form.addEventListener('click', (event) => {
                const copy = event.target.closest('[data-copy]');
                if (copy) copyText(form.querySelector('#' + copy.dataset.copy), copy.lastElementChild);
                const act = (event.target.closest('[data-act]') || { dataset: {} }).dataset;
                ({
                    cancel: () => Shut(),
                    carry: () => {
                        const before = read(form);
                        const take = typedIn.filter((one) => one.carry && none(before[vkey(one)]) && !none(raw(one, other())));
                        put(Object.fromEntries(take.map((one) => [vkey(one), raw(one, other())])));
                        take.forEach((one) => box(vkey(one)).closest('.sp-pair').classList.remove('sp-bad'));
                        flag(take.length > 0 ? '已帶入 ' + take.length + ' 個欄位' : '沒有可以帶入的欄位', 'sp-done', take.length > 0 ? { name: '復原', run: () => { put(Object.fromEntries(take.map((one) => [vkey(one), before[vkey(one)]]))); flag('', ''); } } : null);
                    },
                    both: () => { both = event.target.closest('[data-act]'); form.requestSubmit(); both = null; },
                    act: () => { flag('', ''); if (foot) flag('', '', null, true); ways[acts[act.at].type](acts[act.at]); }
                })[act.act]?.();
            });

            // 儲存時多做一件事的那一顆（例：儲存並辦好）：按的是它才有
            let both = null;
            form.addEventListener('submit', async (event) => {
                event.preventDefault();
                const extra = both;
                const typed = read(form);
                const missing = typedIn.filter((one) => one.need && !many && none(typed[vkey(one)]) && !(one.kind === 'file' && row));
                form.querySelectorAll('.sp-pair').forEach((one) => one.classList.toggle('sp-bad', missing.some((each) => vkey(each) === one.dataset.field)));
                if (missing.length > 0) {
                    owe();
                    form.querySelector('#f-' + missing[0].key)?.focus();
                    return;
                }
                const wrong = typedIn.find((one) => !many && faultOf(one) !== '');
                if (wrong) {
                    flag(wrong.name + '不能用，原因寫在下面', 'sp-warn');
                    form.querySelector('#f-' + wrong.key).focus();
                    return;
                }
                window.Sending(form, true, extra || event.submitter);
                try {
                    const send = (rows, was) => call(extra ? urls.both : urls.save, { kind: page.kind, rows, ...was }).then((answer) => ({ ...(answer || lost()), message: why(answer || lost()) }));
                    if (many) {
                        const touched = (one) => !none(typed[vkey(one)]);
                        const filled = stored.filter(touched);
                        const helpers = typedIn.filter((one) => one.store === false && touched(one));
                        if (filled.length === 0) { flag('還沒有填要改的欄位' + (helpers.length > 0 ? '（' + helpers.map((one) => one.name).join('、') + '只用來挑選，要再選下一格）' : ''), 'sp-warn'); return; }
                        const values = packed(typed, filled);
                        const before = many.map((one) => ({ id: one.id, ...Object.fromEntries(filled.map((field) => [vkey(field), raw(field, one)])) }));
                        const answer = await send(many.map((one) => ({ id: one.id, ...values })), seen(filled, before));
                        if (answer.kind !== 'success') { flag(answer.message, 'sp-warn'); return; }
                        view.picked.clear();
                        Shut(true);
                        await Done(0, '已修改 ' + many.length + ' 筆', async () => {
                            const back = await send(before, seen(filled, many.map((one) => ({ id: one.id, ...values }))));
                            if (back.kind !== 'success') { Note(back.message, null, 'sp-warn'); return; }
                            await Done(0, '已復原 ' + many.length + ' 筆');
                        });
                        return;
                    }
                    if (row && JSON.stringify(typed) === sheet.start) { Shut(true); Note('沒有改動 ' + title); Back(row.id); return; }
                    const answer = await send([{ id: row ? row.id : null, ...packed(typed, stored) }], row ? seen(stored, [{ id: row.id, ...sheet.was }]) : {});
                    if (answer.kind !== 'success') { flag(answer.message, 'sp-warn'); return; }
                    if (extra) { await Made(answer); return; }
                    Shut(true);
                    await Done(answer.id, (row ? '已儲存 ' : '已新增 ') + (answer.name || typed[page.name] || title));
                } finally {
                    window.Sending(form, false);
                }
            });
            // 這一筆剛做好的那一件事：最上面那一列寫做出了什麼
            form.Told = (answer) => done({ look: 'btn-outline-secondary', type: 'go' }, answer);
            // 欄位提示：在一組欄位旁寫一句提示字，交給這一頁自己的程式用
            const caption = (name, words, look) => { const at = setOf(name).querySelector('[data-hint]'); at.textContent = words; at.className = 'fw-normal ms-2 ' + (look || 'sp-cap'); };
            if (page.wire) page.wire({ row, many, form, call, flag, copy: copyText, follow, again: (words) => Stay(row.id, words), renew, hint: caption, read: () => read(form), box, fill: (key, items) => { const at = box(key); const held = at.value; at.Fill(items); at.value = held; } });
            return form;
        }

        // 匯出：查出來的每一筆（照現在的排序），欄位和順序照畫面上顯示的，第一列是欄名；一次跟站台要一段，要完存成 CSV 檔
        async function Export() {
            const cell = (words) => '"' + String(words).replace(/^([=+\-@])/, "'$1").replace(/"/g, '""') + '"';
            const cols = shown();
            const rows = [];
            for (let start = 0; start === rows.length && start < Math.max(data.total, 1); start += CHUNK) {
                const got = await call(urls.list, { kind: page.kind, start, length: CHUNK, sort: view.sort ? view.sort.key : null, desc: Boolean(view.sort && view.sort.desc), ...terms() });
                if (!got) { Note(window.Lost(), null, 'sp-warn'); return; }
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

        // 打字找：查詢區打字停下來時，跟站台要含那個字的值列在下拉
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
            if (hit('#add')) Open(null);
            if (hit('#grid button[data-act="edit"]')) Open(table.row(hit('tr')).data());
            if (hit('#bulkEdit')) Open(null, [...view.picked.values()]);
            if (hit('#moreBtn')) { view.more = !view.more; More(); }
            if (hit('#clear')) { document.querySelectorAll('#query [data-key]').forEach((one) => { one.value = ''; }); Query(); }
            // 「工具」選單：「欄位…」把選單換成欄位設定；「匯出」存成 CSV 檔；「紀錄…」在面板列出這一頁的紀錄
            const menu = () => bootstrap.Dropdown.getOrCreateInstance(document.getElementById('tools'));
            if (hit('[data-tool="cols"]')) { document.getElementById('toolList').hidden = true; document.getElementById('colPanel').hidden = false; Room(); menu().update(); }
            if (hit('[data-tool="export"]')) { menu().hide(); Export(); }
            if (hit('[data-tool="log"]')) { menu().hide(); OpenLog(); }
            if (hit('.sp-ice') && hit('.sp-col')) { flip(view.frozen, hit('.sp-col').dataset.key); Keep(); Cols(); Grid(); }
            if (hit('[data-width]')) {
                const each = Math.max(64, Math.floor((document.getElementById('grid').parentElement.clientWidth - 44 * LEAD - 96) / shown().length));
                view.colW = hit('[data-width]').dataset.width === 'even' ? Object.fromEntries(shown().map((one) => [one.key, each])) : {};
                Keep();
                Grid();
            }
        });

        root.addEventListener('change', (event) => {
            if (event.target.closest('#query combo-field, #query .sp-range')) Query();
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
                if (!event.target.checked && shown().length === 1) { event.target.checked = true; return; }
                view.hidden[event.target.checked ? 'delete' : 'add'](key);
                view.kept[event.target.checked ? 'add' : 'delete'](key);
                Keep();
                Grid();
            }
            if (event.target.id === 'headFix') { view.head = event.target.checked; Keep(); Grid(); }
            if (event.target.id === 'len') { view.len = Number(event.target.value) || view.len; view.at = 0; Keep(); Load(); }
        });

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
            Arrange();
            Grid();
        });
        // 複製格子的字：前段和後段接成同一行
        root.addEventListener('copy', (event) => {
            const grid = event.target.closest?.('#grid');
            if (!grid) return;
            grid.classList.add('sp-copy');
            event.clipboardData.setData('text/plain', String(window.getSelection()));
            grid.classList.remove('sp-copy');
            event.preventDefault();
        });
        // 看全文：字被切掉的格子，滑過寫出全部的字
        root.addEventListener('mouseover', (event) => {
            const cell = event.target.closest('#grid tbody td:not(.sp-act):not(.sp-pick)');
            if (cell) cell.title = [cell, ...cell.querySelectorAll('.sp-cut-a')].some((one) => one.scrollWidth > one.clientWidth + 1) ? cell.textContent : '';
        });
        root.addEventListener('dragend', () => { dragged = ''; document.querySelectorAll(spots).forEach((one) => one.classList.remove('sp-over')); });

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

        root.addEventListener('hidden.bs.dropdown', () => { document.getElementById('toolList').hidden = false; document.getElementById('colPanel').hidden = true; });

        window.addEventListener('resize', () => {
            if (!table) return;
            edge();
            const wide = document.getElementById('grid').parentElement.clientWidth;
            if (wide !== width) Grid(); else Stick();
            Room();
        });

        offer().then((got) => {
            options = got || {};
            Show();
            return Load();
        }).then(async () => {
            // 從別頁指名要看的那一筆（網址的 #id=）：停在它所在的那一頁、打開它
            const asked = new URLSearchParams(location.hash.slice(1)).get('id');
            const now = asked ? await Now(asked) : null;
            if (!now) return;
            history.replaceState(history.state, '', location.pathname + location.search);
            await Load(asked);
            Land(asked);
            Open(now);
        });
    }

    return { Start };
})();
