'use strict';

(function () {
    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const page = One('#mailTemplate');
    const token = One('input[name="__RequestVerificationToken"]', page).value;
    const says = One('#mtSays');
    const list = One('#mtList');
    const stage = One('#mtStage');
    const frame = One('#mtFrame');
    const side = One('#mtSide');
    const menu = One('#mtMenu');
    const menuAt = One('#mtMenuAt');
    const pick = One('#mtFile');
    const linkRow = One('#mtLinkRow');
    const may = One('#mtSave') !== null;

    const kinds = [
        { type: 'text', label: '文字', icon: 'type' },
        { type: 'title', label: '標題', icon: 'heading' },
        { type: 'button', label: '按鈕', icon: 'mouse-pointer-click' },
        { type: 'table', label: '資料表', icon: 'table-2' },
        { type: 'image', label: '圖片', icon: 'image' },
        { type: 'line', label: '分隔線', icon: 'minus' },
    ];
    const pictures = ['image/png', 'image/jpeg', 'image/webp', 'image/svg+xml'];
    const wide = { desk: { common: 720, welcome: 1160 }, phone: { common: 375, welcome: 375 } };

    let letters = [];      // 每一種信：名稱、什麼時候寄、能插入的值、Kunigo 原本的
    let looks = {};        // 整封信的樣子原本的：common、welcome
    let saved = null;      // 上次儲存的 { letters, styles }
    let now = null;        // 畫面上現在的 { letters, styles }；每改一次換一份新的
    let steps = [];        // 復原、重做的每一步 { draft, at, seat, spot }
    let step = 0;
    let last = { key: '', at: 0 };
    let at = '';           // 看的是哪一種信
    let seat = -1;         // 選著第幾塊，沒選是 -1
    let spot = null;       // 游標：{ path 哪一格, from, to }
    let note = null;       // 最上面那一列的一句話 { look, text }
    let composing = false; // 正在選字（注音、拼音）
    let saving = false;

    // ───── 跟站台要、送給站台 ─────

    // 送給站台：連不上、站台回錯誤頁是 null
    const Ask = (url, body) => window.Ask(url, body === undefined ? {} : body instanceof FormData
        ? { method: 'POST', headers: { RequestVerificationToken: token }, body }
        : { method: 'POST', headers: { RequestVerificationToken: token, 'Content-Type': 'application/json' }, body: JSON.stringify(body) });

    // 送出一個動作：回 { kind, message }；連不上也是一種做不成
    const Act = async (url, body) => {
        const back = await Ask(url, body);
        return (back && await back.json().catch(() => null)) || { kind: 'error', message: window.Lost() };
    };

    // ───── 內容 ─────

    const Letter = () => letters.find((one) => one.code === at);
    const Frame = () => Letter().frame;
    const Blocks = () => now.letters[at].blocks;

    // 比一不一樣用的字：空的、預設的不算，欄位的先後不算
    const flat = new WeakMap();
    const Flat = (value) => {
        if (Array.isArray(value)) return '[' + value.map(Flat).join() + ']';
        if (value === null || typeof value !== 'object') return JSON.stringify(String(value));
        if (!flat.has(value)) {
            flat.set(value, '{' + Object.keys(value).sort()
                .filter((key) => ![undefined, null, '', false].includes(value[key]) && !(key === 'align' && value[key] === 'left') && !(key === 'size' && value[key] === 'normal'))
                .map((key) => key + ':' + Flat(value[key])).join() + '}');
        }
        return flat.get(value);
    };

    // 改了還沒儲存的：哪幾封信、哪幾份樣子
    const Dirty = () => ({
        letters: Object.keys(now.letters).filter((code) => Flat(now.letters[code]) !== Flat(saved.letters[code])),
        styles: Object.keys(now.styles).filter((code) => Flat(now.styles[code]) !== Flat(saved.styles[code])),
    });

    // 換一份內容：key 一樣、隔不到一秒的算同一步（連續打字是一步）
    function Put(next, key) {
        if (Flat(next) === Flat(now)) { now = next; return; }
        const same = key && key === last.key && Date.now() - last.at < 1000;
        if (!same) {
            steps = steps.slice(Math.max(0, step - 199), step + 1);
            steps.push({});
            step = steps.length - 1;
        }
        steps[step] = { draft: next, at, seat, spot };
        last = { key: key || '', at: Date.now() };
        now = next;
        note = null;
        Mark();
    }

    // 復原、重做：回到那一步的內容，畫面換到改的那一封、那一塊
    function Turn(way) {
        const to = step + way;
        if (to < 0 || to >= steps.length) return;
        const place = steps[Math.max(step, to)];
        step = to;
        now = steps[to].draft;
        last = { key: '', at: 0 };
        note = null;
        at = place.at || at;
        seat = Math.min(place.seat, Blocks().length - 1);
        spot = steps[to].at === at ? steps[to].spot : null;
        Show();
    }

    const PutLetter = (more, key) => Put({ ...now, letters: { ...now.letters, [at]: { ...now.letters[at], ...more } } }, key);
    const PutBlocks = (blocks, key) => PutLetter({ blocks }, key);
    const PutBlock = (more, key) => PutBlocks(Blocks().map((one, index) => (index === seat ? { ...one, ...more } : one)), key);
    const PutLook = (more, key) => Put({ ...now, styles: { ...now.styles, [Frame()]: { ...now.styles[Frame()], ...more } } }, key);

    // ───── 一段字：一串 { text } 或 { field }，加上 bold、italic、to、url ─────

    const Same = (a, b) => ['bold', 'italic', 'to', 'url'].every((key) => (a[key] || '') === (b[key] || ''));
    const Long = (run) => (run.field ? 1 : run.text.length);
    const Length = (runs) => runs.reduce((sum, run) => sum + Long(run), 0);

    // 併起來：樣子一樣的字接成一段，空的拿掉
    const Tidy = (runs) => runs.filter((run) => run.field || run.text).reduce((all, run) => {
        const before = all[all.length - 1];
        if (before && !before.field && !run.field && Same(before, run)) all[all.length - 1] = { ...before, text: before.text + run.text };
        else all.push(run);
        return all;
    }, []);

    // 切一段：第 from 個到第 to 個，一個值算一個
    function Cut(runs, from, to) {
        let seen = 0;
        return runs.flatMap((run) => {
            const begin = seen;
            seen += Long(run);
            if (seen <= from || begin >= to) return [];
            return [run.field ? run : { ...run, text: run.text.slice(Math.max(0, from - begin), to - begin) }];
        });
    }

    const Mix = (runs, from, to, middle) => Tidy([...Cut(runs, 0, from), ...middle, ...Cut(runs, to, Infinity)]);

    // 主旨、預覽文字：值寫成 {{{代號}}}
    const FromTagged = (text) => text.split(/(\{\{\{[a-z_]+\}\}\})/).filter(Boolean).map((one) => (/^\{\{\{/.test(one) ? { field: one.slice(3, -3) } : { text: one }));
    const ToTagged = (runs) => runs.map((run) => (run.field ? '{{{' + run.field + '}}}' : run.text)).join('');

    // 哪一種格子：runs 有格式有值；tagged 只有字和值；plain 只有字
    const Kind = (path) => (['title', 'preview'].includes(path) ? 'tagged' : path === 'footer' || path.endsWith('.runs') ? 'runs' : 'plain');

    // 拿一格的字
    function Get(path) {
        if (path === 'footer') return now.styles.common.footer;
        const value = path.split('.').reduce((one, key) => one?.[key], now.letters[at]);
        return Kind(path) === 'runs' ? value || [] : Kind(path) === 'tagged' ? FromTagged(value) : [{ text: value || '' }];
    }

    // 換一格的字
    function Set(path, runs, key) {
        if (path === 'footer') return PutLook({ footer: runs }, key);
        const value = Kind(path) === 'runs' ? runs : ToTagged(runs);
        const Deep = (one, keys) => {
            if (keys.length === 0) return value;
            if (Array.isArray(one)) return one.map((each, index) => (index === Number(keys[0]) ? Deep(each, keys.slice(1)) : each));
            return { ...one, [keys[0]]: Deep(one[keys[0]], keys.slice(1)) };
        };
        return PutLetter(Deep(now.letters[at], path.split('.')), key);
    }

    // ───── 畫面上的格子和一段字互換 ─────

    // 值在畫面上寫什麼：範例；站台稱呼跟著現在打的
    const Fields = () => (Letter().fields || []).map((one) => (one.code === 'product' ? { ...one, sample: now.styles.common.product } : one));
    const Sample = (code) => Fields().find((one) => one.code === code)?.sample || code;

    // 畫一格：字、換行、值、粗體、斜體、連結
    function Paint(box, runs) {
        const doc = box.ownerDocument;
        const Tag = (name, inner) => { const one = doc.createElement(name); one.append(...inner); return one; };
        const link = getComputedStyle(One('a', box) || box).color;
        box.replaceChildren(...Tidy(runs).map((run) => {
            let inner;
            if (run.field) {
                inner = [Tag('span', [Sample(run.field)])];
                inner[0].dataset.field = run.field;
            } else {
                inner = run.text.split('\n').flatMap((line, index) => (index ? [doc.createElement('br'), line] : [line])).filter((one) => one !== '');
            }
            if (run.italic) inner = [Tag('em', inner)];
            if (run.bold) inner = [Tag('strong', inner)];
            if (run.to) {
                inner = [Tag('a', inner)];
                Object.assign(inner[0].dataset, { to: run.to, url: run.url || '' });
                if (doc !== document) inner[0].style.color = link;
            }
            const all = doc.createDocumentFragment();
            all.append(...inner);
            return all;
        }));
        Dress(box);
    }

    // 補好一格：真的換行標起來；最後是換行、或整格空的，多一個看得到游標的空行；值不能從中間改
    function Dress(box) {
        All('br:not([data-fill])', box).forEach((one) => { one.dataset.real = ''; });
        All('[data-field]', box).forEach((one) => { one.contentEditable = 'false'; });
        All('br[data-fill]', box).forEach((one) => one.remove());
        const all = Leaves(box);
        const end = all[all.length - 1];
        box.toggleAttribute('data-blank', all.length === 0);
        if (!end || end.text === '\n') {
            const fill = box.ownerDocument.createElement('br');
            fill.dataset.fill = '';
            box.append(fill);
        }
    }

    // 一格裡的每一小塊：字、值、換行，帶著外面那幾層的格式；瀏覽器自己補的空行不算
    function Leaves(box) {
        const all = [];
        const Walk = (node, look) => {
            if (node.nodeType === 3) {
                if (node.data !== '') all.push({ node, text: node.data.replace(/\u00a0/g, ' '), ...look });
            } else if (node.nodeType === 1) {
                if (node.dataset.field) all.push({ node, field: node.dataset.field, ...look });
                else if (node.localName === 'br') { if ('real' in node.dataset) all.push({ node, text: '\n', ...look }); }
                else {
                    const heavy = Number(node.style.fontWeight) >= 600 || /^bold/.test(node.style.fontWeight);
                    const more = { ...look };
                    if (['b', 'strong'].includes(node.localName) || (heavy && node !== box)) more.bold = true;
                    if (['i', 'em'].includes(node.localName) || node.style.fontStyle === 'italic') more.italic = true;
                    if (node.localName === 'a' && node.dataset.to && node !== box) Object.assign(more, { to: node.dataset.to, url: node.dataset.url || '' });
                    node.childNodes.forEach((one) => Walk(one, more));
                }
            }
        };
        box.childNodes.forEach((one) => Walk(one, {}));
        return all;
    }

    const Read = (box) => Tidy(Leaves(box).map(({ node, ...run }) => run));

    // 游標在第幾個：從一格的開頭數，一個值算一個
    function Count(box, node, offset) {
        const mark = box.ownerDocument.createRange();
        mark.setStart(node, offset);
        return Leaves(box).reduce((sum, leaf) => {
            if (leaf.node === node) return sum + Math.min(offset, leaf.text.length);
            const place = box.ownerDocument.createRange();
            place.selectNode(leaf.node);
            return mark.compareBoundaryPoints(Range.START_TO_START, place) > 0 ? sum + Long(leaf) : sum;
        }, 0);
    }

    // 第幾個在哪裡：給瀏覽器放游標的位置
    function Place(box, count) {
        let left = count;
        for (const leaf of Leaves(box)) {
            if (leaf.node.nodeType === 3 && left <= leaf.text.length) return [leaf.node, left];
            if (left === 0) return [leaf.node.parentNode, [...leaf.node.parentNode.childNodes].indexOf(leaf.node)];
            left -= Long(leaf);
        }
        const fill = One('br[data-fill]', box);
        return [box, fill ? [...box.childNodes].indexOf(fill) : box.childNodes.length];
    }

    const Doc = () => frame.contentDocument;
    const Boxes = (path) => [...All('[data-path]', Doc()), ...All('[data-path]', page)].filter((one) => one.dataset.path === path);

    // 記住游標：游標在哪一格的第幾個到第幾個
    function Remember(doc) {
        const chosen = doc.getSelection();
        const node = chosen?.anchorNode;
        const box = node && (node.nodeType === 1 ? node : node.parentElement)?.closest('[data-path]');
        if (!box || !box.isContentEditable || !box.contains(chosen.focusNode)) return;
        const ends = [Count(box, chosen.anchorNode, chosen.anchorOffset), Count(box, chosen.focusNode, chosen.focusOffset)].sort((a, b) => a - b);
        spot = { path: box.dataset.path, from: ends[0], to: ends[1], side: doc === document };
        if (steps[step].at === at) steps[step].spot = spot;
        Tools();
    }

    // 放回游標
    function Focus(next) {
        spot = next || spot;
        if (!spot) return;
        const box = Boxes(spot.path).find((one) => (one.ownerDocument === document) === Boolean(spot.side)) || Boxes(spot.path)[0];
        if (!box) return;
        const chosen = box.ownerDocument.getSelection();
        if (box.ownerDocument !== document) frame.contentWindow.focus();
        box.focus({ preventScroll: true });
        chosen.setBaseAndExtent(...Place(box, spot.from), ...Place(box, spot.to));
    }

    // ───── 中間的信 ─────

    let drawing = false;
    let waiting = 0;

    // 等一下再畫：連續改的時候停下來才畫一次
    function Later(time) {
        clearTimeout(waiting);
        waiting = setTimeout(Draw, time);
    }

    // 畫得出來的內容：還沒打好的數字先用能畫的
    function Drawable() {
        const Fit = (text, low, high) => String(Math.min(high, Math.max(low, Math.round(Number(text)) || low)));
        const common = now.styles.common;
        const mine = now.letters[at];
        return {
            code: at, title: mine.title, preview: mine.preview, heading: mine.heading,
            blocks: JSON.stringify(mine.blocks.map((one) => (one.type === 'image' ? { ...one, width: Fit(one.width, 20, 600) } : one))),
            style: JSON.stringify({ common: { ...common, size: Fit(common.size, 13, 18), radius: Fit(common.radius, 0, 24) }, welcome: now.styles.welcome }),
        };
    }

    // 畫信：跟站台要組好的一封換上去；要的時候又改了、正在選字就等一下再畫
    async function Draw() {
        clearTimeout(waiting);
        if (drawing || composing) { Later(200); return; }
        const want = now;
        const code = at;
        drawing = true;
        const back = await Ask(page.dataset.screen, Drawable());
        const html = back && /^text\/plain/.test(back.headers.get('content-type')) ? await back.text().catch(() => null) : null;
        drawing = false;
        if (want !== now || code !== at || composing) { Later(200); return; }
        if (html === null) { Tell('sp-warn', window.Lost()); return; }
        Swap(html);
    }

    // 換上去：圖沿用畫著的那一張（動畫不會重來），捲動和游標留在原處
    function Swap(html) {
        const doc = Doc();
        const next = new DOMParser().parseFromString(html.replaceAll('src="cid:', 'src="' + page.dataset.image + '?code='), 'text/html');
        const held = All('img', doc);
        const live = doc.hasFocus() && frame === document.activeElement;
        const top = doc.scrollingElement.scrollTop;

        doc.head.replaceChildren(...next.head.childNodes, Skin(doc));
        doc.body.replaceWith(next.body);
        All('img', doc).forEach((one) => {
            const old = held.find((each) => each.getAttribute('src') === one.getAttribute('src'));
            if (!old) return;
            held.splice(held.indexOf(old), 1);
            [...one.attributes].forEach((each) => { if (each.name !== 'src') old.setAttribute(each.name, each.value); });
            one.replaceWith(old);
        });
        Ready();
        doc.scrollingElement.scrollTop = top;
        if (live) Focus();
    }

    // 改信時多出來的樣子：選著的、滑過的那一塊、值、把手、放下的位置；寄出去的信沒有這些
    function Skin(doc) {
        const css = getComputedStyle(document.documentElement);
        const accent = css.getPropertyValue('--accent');
        const skin = doc.createElement('style');
        skin.textContent = `
            html { scrollbar-width: thin; }
            [data-path] { white-space: pre-wrap; outline: none; cursor: text; }
            a { cursor: text; }
            .mt-ring { position: absolute; pointer-events: none; border-radius: 4px; box-shadow: 0 0 0 1px ${css.getPropertyValue('--line-strong')}; }
            .mt-ring[data-on] { box-shadow: 0 0 0 2px ${accent}; }
            :is([data-block]:hover, [data-block][data-on], [data-footer]:focus) [data-field] { background: ${css.getPropertyValue('--accent-bg')}; border-radius: 2px; }
            [data-runs][data-blank]::before { content: attr(data-hint); position: absolute; opacity: .5; pointer-events: none; }
            .mt-grip { position: absolute; display: flex; align-items: center; justify-content: center; width: 20px; height: 28px; padding: 0; border: 0; border-radius: 4px; background: ${css.getPropertyValue('--bg-panel')}; color: ${css.getPropertyValue('--fg-muted')}; box-shadow: 0 0 0 1px ${css.getPropertyValue('--line-strong')}; cursor: grab; touch-action: none; }
            .mt-grip[data-moving] { cursor: grabbing; }
            .mt-grip[hidden], .mt-land[hidden], .mt-ring[hidden] { display: none; }
            .mt-land { position: absolute; height: 3px; background: ${accent}; pointer-events: none; }`;
        return skin;
    }

    // 換好之後：每一格標上是哪一格、能不能改，選著的那一塊標起來，放上把手
    function Ready() {
        const doc = Doc();
        One('[data-heading]', doc)?.setAttribute('data-path', 'heading');
        One('[data-footer]', doc)?.setAttribute('data-path', 'footer');
        Renumber();
        All('[data-path]', doc).forEach((one) => {
            one.contentEditable = String(may);
            one.setAttribute('role', 'textbox');
            Dress(one);
        });
        if (may) {
            const grip = doc.createElement('button');
            grip.type = 'button';
            grip.className = 'mt-grip';
            grip.tabIndex = -1;
            grip.hidden = true;
            grip.setAttribute('aria-label', '拖著換順序');
            grip.append(window.lucide.createElement(window.lucide.GripVertical, { width: 14, height: 14 }));
            const land = doc.createElement('div');
            land.className = 'mt-land';
            land.hidden = true;
            doc.body.append(grip, land);
        }
        doc.body.append(...['', 'on'].map((name) => {
            const ring = doc.createElement('div');
            ring.className = 'mt-ring';
            ring.hidden = true;
            if (name) ring.dataset.on = '';
            return ring;
        }));
        Chosen();
    }

    // 編號：每一塊照現在的順序重新標，裡面的格子跟著
    function Renumber() {
        All('[data-block]', Doc()).forEach((row, index) => {
            row.dataset.block = index;
            All('[data-runs], [data-label]', row).forEach((one) => {
                one.dataset.path = 'blocks.' + index + '.' + (one.dataset.runs || one.dataset.label);
                if (one.dataset.runs === 'runs') one.dataset.hint = Blocks()[index]?.type === 'title' ? '標題' : '打字，或打「/」選一種';
            });
        });
    }

    // 選著的那一塊標起來，把手放到它旁邊
    function Chosen() {
        All('[data-block]', Doc()).forEach((row) => row.toggleAttribute('data-on', Number(row.dataset.block) === seat));
        const on = One('[data-block][data-on]', Doc());
        Ring(One('.mt-ring[data-on]', Doc()), on);
        Ring(One('.mt-ring:not([data-on])', Doc()), null);
        Grip(on);
    }

    // 一塊內容的外框在哪裡：格子扣掉留白，往外多一點
    function Edge(row) {
        const cell = row.cells[0];
        const box = cell.getBoundingClientRect();
        const look = frame.contentWindow.getComputedStyle(cell);
        const view = Doc().scrollingElement;
        const [top, right, bottom, left] = ['Top', 'Right', 'Bottom', 'Left'].map((one) => parseFloat(look['padding' + one]));
        return { left: box.left + left - 8 + view.scrollLeft, top: box.top + top - 5 + view.scrollTop, width: box.width - left - right + 16, height: box.height - top - bottom + 10 };
    }

    // 框：圍在一塊內容外面
    function Ring(ring, row) {
        if (!ring) return;
        ring.hidden = !row;
        if (row) Object.entries(Edge(row)).forEach(([key, value]) => { ring.style[key] = value + 'px'; });
    }

    // 把手：放在一塊的左邊
    function Grip(row) {
        const grip = One('.mt-grip', Doc());
        if (!grip || 'moving' in grip.dataset) return;
        grip.hidden = !row;
        if (!row) return;
        const box = Edge(row);
        grip.dataset.of = row.dataset.block;
        Object.assign(grip.style, { left: Math.max(0, box.left - 24) + 'px', top: box.top + Math.min(0, (box.height - 28) / 2) + 'px' });
    }

    // 拖把手：跟著手指畫出會放在哪兩塊中間，放開就換到那裡
    function Drag(event, grip) {
        event.preventDefault();
        const doc = Doc();
        const land = One('.mt-land', doc);
        const from = Number(grip.dataset.of);
        let to = from;
        grip.dataset.moving = '';
        grip.setPointerCapture(event.pointerId);
        const Move = (moved) => {
            const rows = All('[data-block]', doc).map((row) => row.getBoundingClientRect());
            const view = doc.scrollingElement;
            to = rows.filter((box) => moved.clientY > box.top + box.height / 2).length;
            const edge = to < rows.length ? rows[to].top : rows[rows.length - 1].bottom;
            land.hidden = false;
            Object.assign(land.style, { left: rows[0].left + 'px', width: rows[0].width + 'px', top: edge + view.scrollTop - 1 + 'px' });
            grip.style.top = moved.clientY + view.scrollTop - 14 + 'px';
            const room = frame.contentWindow.innerHeight;
            if (moved.clientY < 40) view.scrollTop -= 12;
            if (moved.clientY > room - 40) view.scrollTop += 12;
        };
        const Up = (moved) => {
            grip.removeEventListener('pointermove', Move);
            grip.removeEventListener('pointerup', Up);
            grip.removeEventListener('pointercancel', Up);
            delete grip.dataset.moving;
            land.hidden = true;
            const place = to > from ? to - 1 : to;
            if (moved.type === 'pointerup' && place !== from) MoveBlock(from, place);
            else Select(from);
        };
        grip.addEventListener('pointermove', Move);
        grip.addEventListener('pointerup', Up);
        grip.addEventListener('pointercancel', Up);
    }

    // 信多寬：電腦、手機的寬度；放不下就整封縮小
    function Fit() {
        if (!now) return;
        const phone = One('#mtPhone').checked;
        const room = { width: stage.clientWidth, height: stage.clientHeight };
        const least = wide[phone ? 'phone' : 'desk'][Frame()];
        const width = phone ? least : Math.max(least, room.width);
        const scale = Math.min(1, room.width / width);
        Object.assign(frame.style, {
            width: width + 'px', height: room.height / scale + 'px',
            transform: 'translateX(' + Math.max(0, (room.width - width * scale) / 2) + 'px) scale(' + scale + ')',
        });
        requestAnimationFrame(Chosen);
    }

    // ───── 一塊一塊 ─────

    // 選一塊：右邊換成它的設定；-1 是沒選，右邊換成整封信
    function Select(index, pane) {
        seat = index;
        Chosen();
        Pane(pane || (index < 0 ? 'whole' : 'block'));
        Side();
        Tools();
    }

    // 一塊新的：每一種剛加上去的樣子
    const Fresh = (type) => ({
        text: { type, runs: [] },
        title: { type, runs: [] },
        button: { type, text: '按鈕', to: Letter().needs || 'site' },
        table: { type, rows: [{ name: '名稱', runs: [] }] },
        line: { type },
    })[type];

    // 加一塊：放在選著的那一塊下面，沒選就放最後；swap 是把選著的那一塊換掉；圖片先選檔
    async function Add(type, swap) {
        const place = seat < 0 ? Blocks().length : seat + (swap ? 0 : 1);
        const block = type === 'image' ? await Picture([...pictures, 'image/gif'], (got) => ({ type, code: got.id, width: Math.min(got.width, 530), alt: '' })) : Fresh(type);
        if (!block) return;
        PutBlocks([...Blocks().slice(0, place), block, ...Blocks().slice(place + (swap ? 1 : 0))]);
        seat = place;
        spot = { text: 'runs', title: 'runs', button: 'text', table: 'rows.0.name' }[type] ? { path: 'blocks.' + place + '.' + { text: 'runs', title: 'runs', button: 'text', table: 'rows.0.name' }[type], from: 0, to: 0 } : null;
        Show();
        frame.focus();
    }

    // 換順序：第 from 塊換到第 to 塊的位置
    function MoveBlock(from, to) {
        const blocks = [...Blocks()];
        blocks.splice(to, 0, ...blocks.splice(from, 1));
        PutBlocks(blocks);
        seat = to;
        spot = null;
        Show();
    }

    // 刪除選著的那一塊
    function DropBlock() {
        PutBlocks(Blocks().filter((one, index) => index !== seat));
        seat = Math.min(seat, Blocks().length - 1);
        spot = null;
        Show();
    }

    // Enter：從游標切開，後面的變成下面新的一塊文字；先在畫面上切好，接著打的字才不會掉
    function Split(path, from, to) {
        const index = Number(path.split('.')[1]);
        const block = Blocks()[index];
        const runs = Get(path);
        const before = Cut(runs, 0, from);
        const after = Cut(runs, to, Infinity);
        PutBlocks([...Blocks().slice(0, index), { ...block, runs: Tidy(before) }, { ...(block.type === 'text' ? block : { type: 'text', align: block.align }), runs: Tidy(after) }, ...Blocks().slice(index + 1)]);
        const row = One('[data-block="' + index + '"]', Doc());
        const next = row.cloneNode(true);
        row.after(next);
        Renumber();
        Paint(One('[data-runs]', row), before);
        Paint(One('[data-runs]', next), after);
        seat = index + 1;
        Focus({ path: 'blocks.' + seat + '.runs', from: 0, to: 0 });
        Select(seat);
        Later(150);
    }

    // 在一塊的開頭按 Backspace：接到上面那一塊文字後面；上面不是文字、這一塊又是空的就刪掉它
    function Join(path) {
        const index = Number(path.split('.')[1]);
        const above = Blocks()[index - 1];
        const mine = Get(path);
        if (above && ['text', 'title'].includes(above.type)) {
            const place = Length(above.runs);
            const runs = Tidy([...above.runs, ...mine]);
            PutBlocks([...Blocks().slice(0, index - 1), { ...above, runs }, ...Blocks().slice(index + 1)]);
            One('[data-block="' + index + '"]', Doc()).remove();
            Renumber();
            Paint(Boxes('blocks.' + (index - 1) + '.runs')[0], runs);
            Focus({ path: 'blocks.' + (index - 1) + '.runs', from: place, to: place });
            Select(index - 1);
            Later(150);
        } else if (mine.length === 0 && Blocks().length > 1) {
            seat = index;
            DropBlock();
        }
    }

    // ───── 改字 ─────

    // 換掉一格的字：每一處畫著這一格的都換，游標放到指定的位置
    function Write(path, runs, from, to, key) {
        const place = spot;
        Set(path, runs, key);
        Boxes(path).forEach((one) => Paint(one, Get(path)));
        Focus({ ...place, path, from, to: to ?? from });
        Tools();
        if (path !== 'title' && path !== 'preview') Later(150);
    }

    // 打字：畫面上那一格的字讀回來；別處畫著同一格的跟著換
    function Typed(box) {
        const path = box.dataset.path;
        const runs = Read(box);
        Set(path, Kind(path) === 'runs' ? runs : runs.map(({ text, field }) => (field ? { field } : { text })), 'type ' + path);
        Boxes(path).filter((one) => one !== box).forEach((one) => Paint(one, Get(path)));
        box.toggleAttribute('data-blank', runs.length === 0);
        Side();
        if (box.ownerDocument === document && !['title', 'preview'].includes(path)) Later(300);
        Remember(box.ownerDocument);
    }

    // 貼上的內容：只留字、粗體、斜體、連結；一段一行
    function Pasted(data) {
        const html = data.getData('text/html');
        if (!html) return [{ text: data.getData('text/plain').replace(/\r\n?/g, '\n') }];
        const runs = [];
        const Break = () => { if (runs.length && !runs[runs.length - 1].text.endsWith('\n')) runs.push({ text: '\n' }); };
        const Walk = (node, look) => {
            if (node.nodeType === 3) { runs.push({ text: node.data.replace(/\s+/g, ' '), ...look }); return; }
            if (node.nodeType !== 1 || RichField.drop.has(node.localName)) return;
            if (node.localName === 'br') { runs.push({ text: '\n' }); return; }
            const { bold, italic } = RichField.Look(node, node.localName);
            const href = node.localName === 'a' ? String(node.getAttribute('href')).trim() : '';
            const more = { ...look, ...(bold && { bold }), ...(italic && { italic }), ...(/^(https?:\/\/|mailto:)\S+$/i.test(href) && { to: 'url', url: href }) };
            const line = RichField.blocks.has(node.localName) || RichField.kept.has(node.localName);
            if (line) Break();
            node.childNodes.forEach((one) => Walk(one, more));
            if (line) Break();
        };
        Walk(new DOMParser().parseFromString(html, 'text/html').body, {});
        const got = Tidy(runs.filter((run, index) => !(run.text === ' ' && (index === 0 || runs[index - 1].text.endsWith('\n')))));
        if (got.length) got[0] = { ...got[0], text: got[0].text.trimStart() };
        if (got.length) got[got.length - 1] = { ...got[got.length - 1], text: got[got.length - 1].text.trimEnd() };
        return Tidy(got);
    }

    // 放進游標的位置：那一格放不下的格式拿掉
    function Insert(runs) {
        const { path, from, to } = spot;
        const Fits = { runs: (run) => run, tagged: ({ text, field }) => (field ? { field } : { text: text.replace(/\s+/g, ' ') }), plain: ({ text, field }) => ({ text: (field ? Sample(field) : text).replace(/\s+/g, ' ') }) }[Kind(path)];
        const middle = runs.map(Fits);
        Write(path, Mix(Get(path), from, to, middle), from + Length(middle));
    }

    // 選著的字換格式：fn 給每一段新的樣子
    function Format(fn, range) {
        const { path, from, to } = range || spot;
        const runs = Get(path);
        Write(path, Mix(runs, from, to, Cut(runs, from, to).map(fn)), from, to);
    }

    // 粗體、斜體：選著的都是就拿掉，不是就加上；沒選字時接著打的字用它
    function Bold(name) {
        if (!spot || Kind(spot.path) !== 'runs') return;
        if (spot.from === spot.to) {
            Focus();
            (spot.side ? document : Doc()).execCommand(name);
            return;
        }
        const all = Cut(Get(spot.path), spot.from, spot.to).every((run) => run[name]);
        Format((run) => ({ ...run, [name]: !all }));
    }

    // 游標在哪一段連結裡：從頭到尾；選著字就是選的那一段
    function Linked() {
        if (!spot || Kind(spot.path) !== 'runs') return null;
        if (spot.from !== spot.to) return { ...spot, run: Cut(Get(spot.path), spot.from, spot.to).find((run) => run.to) };
        let seen = 0;
        let found = null;
        Get(spot.path).forEach((run) => {
            const begin = seen;
            seen += Long(run);
            if (!run.to) return;
            if (found && found.to === begin && found.run.to === run.to && (found.run.url || '') === (run.url || '')) found.to = seen;
            else if (!found || found.to < spot.from) found = { ...spot, from: begin, to: seen, run };
        });
        return found && found.from <= spot.from && found.to >= spot.from ? found : null;
    }

    // 能連到哪裡：這一種信有的連結、站台、客服、自己填
    const Ways = (path, none) => [
        ...(none ? [{ value: '', label: '無連結' }] : []),
        ...(path !== 'footer' && Letter().needs === 'setup' ? [{ value: 'setup', label: '設定密碼' }] : []),
        ...(path !== 'footer' && Letter().needs === 'not_me' ? [{ value: 'not_me', label: '不是我' }] : []),
        { value: 'site', label: '站台' }, { value: 'support', label: '寫信給客服' }, { value: 'url', label: '自訂網址' },
    ];

    // 工具列：跟著游標亮、暗；沒有游標、那一格放不了的就不能按
    function Tools() {
        if (!may) return;
        const kind = spot && Boxes(spot.path).length > 0 ? Kind(spot.path) : '';
        const chosen = kind === 'runs' ? Cut(Get(spot.path), spot.from === spot.to ? Math.max(0, spot.from - 1) : spot.from, spot.to) : [];
        [['#mtBold', 'bold'], ['#mtItalic', 'italic']].forEach(([id, name]) => {
            One(id).disabled = kind !== 'runs';
            One(id).setAttribute('aria-pressed', String(chosen.length > 0 && chosen.every((run) => run[name])));
        });
        const link = Linked();
        One('#mtLink').disabled = !link;
        One('#mtLink').setAttribute('aria-pressed', String(Boolean(link?.run)));
        One('#mtValue').disabled = !['runs', 'tagged'].includes(kind);
        if (!link) Link(false);
    }

    // 連結那一列：打開時帶著現在連到哪裡
    let linking = null;
    function Link(open) {
        if (!linkRow || linkRow.hidden === !open) return;
        linkRow.hidden = !open;
        One('#mtLink').setAttribute('aria-expanded', String(open));
        if (!open) return;
        linking = Linked();
        const to = One('#mtLinkTo');
        const ways = Ways(linking.path);
        to.Fill(ways);
        to.value = linking.run?.to || ways[0].value;
        One('#mtLinkUrl').value = linking.run?.url || '';
        One('#mtLinkUrl').hidden = to.value !== 'url';
        One('#mtLinkDrop').hidden = !linking.run;
    }

    // ───── 選單 ─────

    // 打開一張選單：選了做 run，沒選就收起做 leave；at 是 { rect 貼在哪裡, element 在哪個元件上 }
    let after = null;
    function Menu(items, at, run, leave) {
        window.CloseMenus();
        menu.replaceChildren(...items.map((one) => {
            const row = document.createElement('button');
            row.type = 'button';
            row.className = 'dropdown-item';
            if (one.icon) row.innerHTML = '<i data-lucide="' + one.icon + '" aria-hidden="true"></i>';
            const name = document.createElement('span');
            name.textContent = one.label;
            row.append(name);
            if (one.hint) {
                const hint = document.createElement('small');
                hint.textContent = one.hint;
                row.append(hint);
            }
            row.addEventListener('click', () => { after = () => run(one); });
            return row;
        }));
        window.lucide.createIcons();
        after = leave;
        window.ShowMenu(menuAt, { rect: () => at.rect, element: at.element, placement: 'bottom-start' });
        if (at.element !== frame) at.element.setAttribute('aria-expanded', 'true');
        menu.firstElementChild.focus();
    }

    // 選單收起之後：做選到的那一件，沒選就做沒選時的
    menuAt.addEventListener('hidden.bs.dropdown', () => {
        ['#mtAdd', '#mtValue'].forEach((id) => One(id)?.setAttribute('aria-expanded', 'false'));
        const go = after;
        after = null;
        go();
    });

    // 游標在畫面上的位置：信縮小了也算進去
    function CaretBox(box) {
        const outer = frame.getBoundingClientRect();
        const scale = outer.width / frame.clientWidth;
        const inner = box.getBoundingClientRect();
        return new DOMRect(outer.left + inner.left * scale, outer.top + inner.top * scale, inner.width * scale, inner.height * scale);
    }

    // ───── 圖 ─────

    // 放一張圖：選檔、縮好、存到站台，回 make(圖) 做出來的；沒選、不收的是 null
    function Picture(accept, make) {
        pick.accept = accept.join(',');
        pick.value = '';
        return new Promise((done) => {
            pick.onchange = async () => {
                const slow = setTimeout(() => Tell('', '正在處理這張圖'), 300);
                const got = await window.ReadPicture(pick.files[0], { kinds: accept, longest: 1200, most: 1024 * 1024 });
                clearTimeout(slow);
                if (got.why) {
                    Tell('sp-warn', { kind: accept.includes('image/gif') ? '要放圖檔（PNG、JPG、WebP、SVG、GIF）' : '要放圖檔（PNG、JPG、WebP、SVG）', big: '一張圖最大 1 MB' }[got.why]);
                    done(null);
                    return;
                }
                const sent = new FormData();
                Object.entries({ width: got.width, height: got.height, tone: got.tone }).forEach(([key, value]) => sent.append(key, value));
                sent.append('file', got.blob, 'picture');
                const answer = await Act(page.dataset.picture, sent);
                if (answer.kind !== 'success') Tell('sp-warn', answer.message);
                done(answer.kind === 'success' ? make({ ...got, id: answer.id }) : null);
            };
            pick.oncancel = () => done(null);
            pick.click();
        });
    }

    // ───── 右邊的設定 ─────

    // 換右邊：這一塊、整封信、版本
    function Pane(name) {
        side.dataset.pane = name;
        All('[data-pane-of]', side).forEach((one) => { one.hidden = !one.dataset.paneOf.split(' ').includes(name); });
        All('[data-pane-to]', side).forEach((one) => {
            one.classList.toggle('active', one.dataset.paneTo === name);
            one.setAttribute('aria-selected', String(one.dataset.paneTo === name));
        });
    }

    // 換一格的值：正在打的那一格不動
    const Fill = (field, value) => { if (field !== document.activeElement && !field.contains(document.activeElement) && field.value !== String(value ?? '')) field.value = String(value ?? ''); };

    // 右邊跟著選的那一塊、現在的樣子
    function Side() {
        const block = Blocks()[seat];
        One('#mtNoBlock').hidden = Boolean(block);
        One('#mtBlockForm').hidden = !block;
        One('#mtBlockForm').disabled = !may;
        if (block) {
            One('#mtKind').textContent = kinds.find((one) => one.type === block.type).label;
            One('#mtUp').disabled = seat === 0;
            One('#mtDown').disabled = seat === Blocks().length - 1;
            All('[data-of]', side).forEach((one) => { one.hidden = !one.dataset.of.split(' ').includes(block.type); });
            All('[data-set]', side).forEach((field) => {
                const value = block[field.dataset.set] || { align: 'left', size: 'normal' }[field.dataset.set] || '';
                if (field.type === 'radio') field.checked = field.value === value;
                else if (field.dataset.set === 'to') { field.Fill(Ways('blocks', block.type === 'image')); field.value = value; }
                else Fill(field, value);
            });
            One('#mtUrlRow').hidden = !['button', 'image'].includes(block.type) || block.to !== 'url';
            if (block.type === 'table') Rows(block.rows);
        }

        All('[data-frame]', side).forEach((form) => {
            form.hidden = form.dataset.frame !== Frame();
            form.disabled = !may;
            const look = now.styles[form.dataset.frame];
            All('[data-look]', form).forEach((field) => Fill(field, look[field.dataset.look]));
            All('[data-back]', form).forEach((one) => { one.disabled = Flat({ a: look[one.dataset.back] }) === Flat({ a: looks[form.dataset.frame][one.dataset.back] }); });
        });
        All('.mt-line', page).filter((one) => one.dataset.path && one !== document.activeElement).forEach((one) => {
            one.contentEditable = String(may);
            Paint(one, Get(one.dataset.path));
        });
    }

    // 資料表的每一列：列數變了、換一塊才重新排，不然只換字
    function Rows(rows) {
        const box = One('#mtRows');
        const mine = at + seat;
        if (box.dataset.mine !== mine || box.children.length !== rows.length) {
            box.dataset.mine = mine;
            box.replaceChildren(...rows.map(() => One('#mtRow').content.cloneNode(true)));
            window.lucide.createIcons();
        }
        [...box.children].forEach((item, index) => {
            Fill(One('[data-role="name"]', item), rows[index].name);
            One('[data-role="value"]', item).dataset.path = 'blocks.' + seat + '.rows.' + index + '.runs';
            One('[data-row="up"]', item).disabled = index === 0;
            One('[data-row="down"]', item).disabled = index === rows.length - 1;
            One('[data-row="drop"]', item).disabled = rows.length === 1;
        });
    }

    // ───── 左邊和最上面 ─────

    // 左邊的每一種信：選著的、改過的、還沒儲存的
    function List() {
        if (list.children.length !== letters.length) {
            list.replaceChildren(...letters.map((one) => {
                const row = One('#mtOne').content.cloneNode(true).firstElementChild;
                row.dataset.code = one.code;
                One('[data-role="name"]', row).textContent = one.name;
                One('[data-role="note"]', row).textContent = one.note;
                return row;
            }));
        }
        const dirty = Dirty();
        [...list.children].forEach((row, index) => {
            const one = letters[index];
            row.classList.toggle('active', one.code === at);
            row.setAttribute('aria-current', String(one.code === at));
            One('[data-role="mark"]', row).textContent = dirty.letters.includes(one.code) ? '尚未儲存' : Flat(now.letters[one.code]) !== Flat(one.original) ? '改過' : '';
        });
    }

    // 最上面那一列：一句話，或改了哪幾封；復原、重做、取消、儲存能不能按
    function Mark() {
        List();
        const dirty = Dirty();
        const names = [...letters.filter((one) => dirty.letters.includes(one.code)).map((one) => one.name),
            ...dirty.styles.map((code) => ({ common: '整體設定', welcome: '歡迎信的整體設定' })[code])];
        says.textContent = note ? note.text : names.length ? says.dataset.some + names.join('、') : says.dataset.none;
        says.className = 'mt-says ' + (note ? note.look : names.length ? 'text-body' : 'sp-cap');
        if (!may) { if (!note) says.textContent = ''; return; }
        One('#mtUndo').disabled = step === 0;
        One('#mtRedo').disabled = step >= steps.length - 1;
        One('#mtCancel').disabled = One('#mtSave').disabled = names.length === 0 || saving;
        One('#mtReset').disabled = Flat(now.letters[at]) === Flat(Letter().original);
        One('#mtLookReset').disabled = Flat(now.styles[Frame()]) === Flat(looks[Frame()]);
    }

    function Tell(look, text) {
        note = { look, text };
        Mark();
    }

    // 全部跟著現在的內容換
    function Show() {
        Pane(side.dataset.pane === 'version' ? 'version' : seat < 0 ? 'whole' : 'block');
        Side();
        Mark();
        Tools();
        Fit();
        Draw();
    }

    // 窄螢幕：換看哪一欄
    function Column(name) {
        page.dataset.show = name;
        All('[data-turn]', page).forEach((one) => {
            one.classList.toggle('active', one.dataset.turn === name);
            one.setAttribute('aria-selected', String(one.dataset.turn === name));
        });
        Fit();
    }

    // 換一種信
    function Open(code) {
        at = code;
        seat = -1;
        spot = null;
        last = { key: '', at: 0 };
        note = null;
        Doc().scrollingElement.scrollTop = 0;
        history.replaceState(null, '', '#' + code);
        if (side.dataset.pane === 'version') Versions();
        Show();
    }

    // ───── 儲存、版本 ─────

    // 站台上的每一封和樣子
    async function Load() {
        const back = await Ask(page.dataset.data);
        const got = back && await back.json().catch(() => null);
        if (!got) return null;
        letters = got.letters.map((one) => ({ ...one, fields: JSON.parse(one.fields), original: JSON.parse(one.original) }));
        looks = Object.fromEntries(got.styles.map((one) => [one.code, JSON.parse(one.original)]));
        return {
            letters: Object.fromEntries(got.letters.map((one) => [one.code, { title: one.title, preview: one.preview, heading: one.heading, blocks: JSON.parse(one.blocks) }])),
            styles: Object.fromEntries(got.styles.map((one) => [one.code, JSON.parse(one.style)])),
        };
    }

    // 換成站台現在的：畫面上跟 base 一樣的用站台的，之後又改的留著；復原的每一步補上那時還沒有的信
    function Take(got, base) {
        const Keep = (part) => Object.fromEntries(Object.keys(got[part]).map((code) => [code, now[part][code] === base[part][code] ? got[part][code] : now[part][code]]));
        saved = got;
        now = { letters: Keep('letters'), styles: Keep('styles') };
        steps = steps.map((one, index) => ({ ...one, draft: index === step ? now : { ...one.draft, letters: { ...got.letters, ...one.draft.letters } } }));
        last = { key: '', at: 0 };
    }

    // 新增一封：存一封只有名稱的，內容由站台帶好，再打開它
    async function Create() {
        const form = One('#mtNew');
        window.Sending(form, true);
        const answer = await Act(page.dataset.save, { letters: [{ name: One('#mtNewName').value }] });
        const got = answer.kind === 'success' && await Load();
        window.Sending(form, false);
        if (got) {
            form.reset();
            Take(got, saved);
            Open(answer.id);
            One('[data-code="' + answer.id + '"]', list).scrollIntoView({ block: 'nearest' });
            Column('letter');
        }
        Tell(got ? 'sp-done' : 'sp-warn', got ? answer.message + ' ' + answer.name : answer.kind === 'success' ? window.Lost() : answer.message);
    }

    // 儲存：改過的一次送；存好之後畫面用站台存的那一份，存的時候又改的留著
    async function Save() {
        const dirty = Dirty();
        const sent = now;
        saving = true;
        window.Sending(One('#mtForm'), true, One('#mtSave'));
        Mark();
        const answer = await Act(page.dataset.save, {
            letters: dirty.letters.map((code) => ({ code, ...sent.letters[code], blocks: JSON.stringify(sent.letters[code].blocks) })),
            styles: dirty.styles.map((code) => ({ code, style: JSON.stringify(sent.styles[code]) })),
        });
        const got = answer.kind === 'success' && await Load();
        saving = false;
        window.Sending(One('#mtForm'), false);
        if (got) {
            Take(got, sent);
            Side();
            if (side.dataset.pane === 'version') Versions();
        }
        Tell(got ? 'sp-done' : 'sp-warn', got ? answer.message : answer.kind === 'success' ? window.Lost() : answer.message);
    }

    // 版本：右邊換成這一封和整封信存過的每一版
    async function Versions() {
        Pane('version');
        Column(page.dataset.show === 'list' ? 'list' : 'side');
        const code = at;
        const back = await Ask(page.dataset.versions + '?code=' + encodeURIComponent(code));
        const html = back && await back.text().catch(() => null);
        if (code !== at) return;
        if (html === null) Tell('sp-warn', window.Lost());
        else One('#mtVersions').innerHTML = html;
    }

    // ───── 每一格共用的操作：信裡和旁邊的格子都一樣 ─────

    const Box = (event) => (event.target.nodeType === 1 ? event.target : event.target.parentElement)?.closest('[data-path]');

    // 游標在一格的頭尾時，方向鍵換到上一格、下一格
    function Step(event, box) {
        const way = { ArrowUp: -1, ArrowLeft: -1, ArrowDown: 1, ArrowRight: 1 }[event.key];
        if (!way || event.shiftKey || event.ctrlKey || event.altKey || event.metaKey || box.ownerDocument === document || !spot || spot.from !== spot.to) return;
        const doc = box.ownerDocument;
        const upright = event.key === 'ArrowUp' || event.key === 'ArrowDown';
        if (upright) {
            const caret = doc.getSelection().getRangeAt(0).getClientRects()[0] || box.getBoundingClientRect();
            const edge = box.getBoundingClientRect();
            if (way < 0 ? caret.top - edge.top > caret.height * .8 : edge.bottom - caret.bottom > caret.height * .8) return;
        } else if (spot.from !== (way < 0 ? 0 : Length(Get(box.dataset.path)))) return;
        const all = All('[data-path]', doc);
        const next = all[all.indexOf(box) + way];
        if (!next) return;
        event.preventDefault();
        const place = way < 0 ? Length(Get(next.dataset.path)) : 0;
        Focus({ path: next.dataset.path, from: place, to: place });
        next.scrollIntoView({ block: 'nearest' });
    }

    function Bind(root) {
        root.addEventListener('compositionstart', (event) => { if (Box(event)) composing = true; });
        root.addEventListener('compositionend', (event) => {
            composing = false;
            if (Box(event)) Typed(Box(event));
        });
        root.addEventListener('input', (event) => {
            const box = Box(event);
            if (!box) return;
            event.stopPropagation();
            if (!composing) Typed(box);
        });
        root.addEventListener('beforeinput', (event) => {
            const box = Box(event);
            if (!box || composing) return;
            Remember(box.ownerDocument);
            const path = box.dataset.path;
            const text = path.startsWith('blocks.') && path.split('.').length === 3 && Kind(path) === 'runs';
            const own = {
                insertParagraph: () => { if (text) Split(path, spot.from, spot.to); else if (Kind(path) === 'runs') Insert([{ text: '\n' }]); },
                insertLineBreak: () => { if (Kind(path) === 'runs') Insert([{ text: '\n' }]); },
                formatBold: () => Bold('bold'),
                formatItalic: () => Bold('italic'),
                formatUnderline: () => {},
                historyUndo: () => Turn(-1),
                historyRedo: () => Turn(1),
                insertFromPaste: () => {},
                insertFromDrop: () => {},
            }[event.inputType];
            const slash = event.inputType === 'insertText' && event.data === '/' && text && Get(path).length === 0;
            const join = event.inputType === 'deleteContentBackward' && text && spot.from === 0 && spot.to === 0;
            if ((event.inputType === 'formatBold' || event.inputType === 'formatItalic') && Kind(path) === 'runs' && spot.from === spot.to) return;
            if (!own && !slash && !join) return;
            event.preventDefault();
            if (own) own();
            if (join) Join(path);
            if (slash) {
                seat = Number(path.split('.')[1]);
                Menu(kinds, { rect: CaretBox(box), element: frame }, (one) => Add(one.type, true), () => { Focus(); Insert([{ text: '/' }]); });
            }
        });
        root.addEventListener('paste', (event) => {
            const box = Box(event);
            if (!box) return;
            event.preventDefault();
            Remember(box.ownerDocument);
            Insert(Pasted(event.clipboardData));
        });
        ['dragover', 'drop'].forEach((name) => root.addEventListener(name, (event) => { if (Box(event) || root === Doc()) event.preventDefault(); }));
        root.addEventListener('keydown', (event) => {
            const box = Box(event);
            if (box && !event.isComposing) Remember(box.ownerDocument);
            const key = (event.ctrlKey || event.metaKey) && !event.altKey ? event.key.toLowerCase() : '';
            const run = { z: () => Turn(event.shiftKey ? 1 : -1), y: () => Turn(1), ...(box && { b: () => Bold('bold'), i: () => Bold('italic') }) }[key];
            if (run && may && !linkRow.contains(event.target)) {
                event.preventDefault();
                event.stopPropagation();
                run();
            } else if (box && !event.isComposing) {
                Step(event, box);
            }
        });
    }

    // ───── 接起來 ─────

    // 信裡的按、滑過、游標
    function Letters() {
        const doc = Doc();
        Bind(doc);
        doc.addEventListener('selectionchange', () => { if (!composing) Remember(doc); });
        doc.addEventListener('click', (event) => {
            if (event.target.closest('a')) event.preventDefault();
            const row = event.target.closest('[data-block]');
            if (event.target.closest('.mt-grip')) return;
            Select(row ? Number(row.dataset.block) : -1);
        });
        doc.addEventListener('focusin', (event) => {
            const row = event.target.closest('[data-block]');
            if (row && Number(row.dataset.block) !== seat) Select(Number(row.dataset.block));
        });
        doc.addEventListener('pointerdown', (event) => {
            window.CloseMenus();
            const grip = event.target.closest('.mt-grip');
            if (grip && event.button === 0) Drag(event, grip);
        });
        doc.addEventListener('pointerover', (event) => {
            const row = event.target.closest('[data-block]');
            if (event.pointerType !== 'mouse' || event.target.closest('.mt-grip')) return;
            Ring(One('.mt-ring:not([data-on])', doc), row);
            if (row) Grip(row);
        });
    }

    Bind(page);
    document.addEventListener('selectionchange', () => { if (!composing && page.contains(document.activeElement) && document.activeElement !== frame) Remember(document); });
    page.addEventListener('focusin', (event) => {
        const box = event.target.closest('.mt-line[data-path]');
        if (box) Remember(document);
    });

    list.addEventListener('click', (event) => {
        const row = event.target.closest('[data-code]');
        if (!row) return;
        Open(row.dataset.code);
        Column('letter');
    });
    page.addEventListener('click', (event) => {
        const turn = event.target.closest('[data-turn]');
        const pane = event.target.closest('[data-pane-to]');
        if (turn) Column(turn.dataset.turn);
        if (pane) Pane(pane.dataset.paneTo);
    });
    One('#mtPhone').checked = document.documentElement.clientWidth < 600;
    All('[name="mtWide"]').forEach((one) => one.addEventListener('change', Fit));
    new ResizeObserver(Fit).observe(stage);

    One('#mtPast').addEventListener('click', Versions);
    One('#mtBack').addEventListener('click', () => Pane(seat < 0 ? 'whole' : 'block'));

    One('#mtTest')?.addEventListener('click', async () => {
        const answer = await Act(page.dataset.test, { letter: { ...Drawable(), style: JSON.stringify(now.styles), blocks: JSON.stringify(Blocks()) } });
        Tell(answer.kind === 'success' ? 'sp-done' : 'sp-warn', answer.message);
    });

    if (may) {
        One('#mtUndo').addEventListener('click', () => Turn(-1));
        One('#mtRedo').addEventListener('click', () => Turn(1));
        One('#mtForm').addEventListener('submit', (event) => { event.preventDefault(); Save(); });
        One('#mtNew').addEventListener('submit', (event) => { event.preventDefault(); Create(); });
        One('#mtCancel').addEventListener('click', () => { Put(saved); seat = Math.min(seat, Blocks().length - 1); spot = null; Show(); });
        One('#mtReset').addEventListener('click', () => { PutLetter(Letter().original); seat = -1; spot = null; Show(); });
        One('#mtLookReset').addEventListener('click', () => { Put({ ...now, styles: { ...now.styles, [Frame()]: looks[Frame()] } }); Show(); });

        One('#mtTools').addEventListener('mousedown', (event) => {
            event.preventDefault();
            Remember(document.activeElement === frame ? Doc() : document);
        });
        One('#mtBold').addEventListener('click', () => Bold('bold'));
        One('#mtItalic').addEventListener('click', () => Bold('italic'));
        One('#mtLink').addEventListener('click', () => Link(linkRow.hidden));
        One('#mtAdd').addEventListener('click', (event) => {
            event.stopPropagation();
            Menu(kinds, { rect: One('#mtAdd').getBoundingClientRect(), element: One('#mtAdd') }, (one) => Add(one.type), () => One('#mtAdd').focus());
        });
        One('#mtValue').addEventListener('click', (event) => {
            event.stopPropagation();
            const known = spot.path === 'footer' ? Fields().slice(-4) : Fields();
            Menu(known.map((one) => ({ label: one.name, hint: one.sample, code: one.code })), { rect: One('#mtValue').getBoundingClientRect(), element: One('#mtValue') }, (one) => { Focus(); Insert([{ field: one.code }]); }, () => Focus());
        });
        One('#mtLinkTo').addEventListener('change', (event) => { One('#mtLinkUrl').hidden = event.currentTarget.value !== 'url'; });
        One('#mtLinkSet').addEventListener('click', () => {
            const to = One('#mtLinkTo').value;
            Format((run) => ({ ...run, to, url: to === 'url' ? One('#mtLinkUrl').value.trim() : '' }), linking);
            Link(false);
        });
        One('#mtLinkUrl').addEventListener('keydown', (event) => { if (event.key === 'Enter') One('#mtLinkSet').click(); });
        One('#mtLinkDrop').addEventListener('click', () => {
            Format(({ to, url, ...run }) => run, linking);
            Link(false);
        });

        One('#mtUp').addEventListener('click', () => MoveBlock(seat, seat - 1));
        One('#mtDown').addEventListener('click', () => MoveBlock(seat, seat + 1));
        One('#mtDrop').addEventListener('click', DropBlock);
        One('#mtSwap').addEventListener('click', async () => {
            const got = await Picture([...pictures, 'image/gif'], (one) => ({ code: one.id, width: Math.min(one.width, 530) }));
            if (got) { PutBlock(got); Show(); }
        });
        side.addEventListener('click', async (event) => {
            const put = event.target.closest('[data-put]');
            const back = event.target.closest('[data-back]');
            const row = event.target.closest('[data-row]');
            const got = put && await Picture(pictures, (one) => ({ [put.dataset.put]: one.id }));
            if (got) { PutLook(got); Show(); }
            if (back) { PutLook({ [back.dataset.back]: looks[Frame()][back.dataset.back] }); Show(); }
            if (row) {
                const place = [...One('#mtRows').children].indexOf(row.closest('li'));
                const rows = [...Blocks()[seat].rows];
                const [one] = rows.splice(place, 1);
                if (row.dataset.row !== 'drop') rows.splice(place + (row.dataset.row === 'up' ? -1 : 1), 0, one);
                PutBlock({ rows });
                Show();
            }
        });
        One('#mtRowAdd').addEventListener('click', () => {
            PutBlock({ rows: [...Blocks()[seat].rows, { name: '', runs: [] }] });
            Show();
            One('#mtRows > li:last-child [data-role="name"]').focus();
        });

        // 右邊的格子變了：換掉那一塊、那一份樣子的值
        const Changed = (event) => {
            const set = event.target.closest('[data-set]');
            const look = event.target.closest('[data-look]');
            const name = event.target.closest('#mtRows [data-role="name"]');
            const place = name && [...One('#mtRows').children].indexOf(name.closest('li'));
            if (set && (set.type !== 'radio' || set.checked)) PutBlock({ [set.dataset.set]: set.value }, 'set ' + set.dataset.set);
            if (look) PutLook({ [look.dataset.look]: look.value }, 'look ' + look.dataset.look);
            if (name) PutBlock({ rows: Blocks()[seat].rows.map((one, index) => (index === place ? { ...one, name: name.value } : one)) }, 'name ' + place);
            if (!set && !look && !name) return;
            Side();
            Later(120);
        };
        side.addEventListener('input', Changed);
        side.addEventListener('change', Changed);

        One('#mtVersions').addEventListener('click', (event) => {
            const one = event.target.closest('[data-source]');
            if (!one) return;
            const { source, code, title, preview, heading, blocks, style } = one.dataset;
            if (source === 'letter') PutLetter({ title, preview, heading, blocks: JSON.parse(blocks) });
            else Put({ ...now, styles: { ...now.styles, [code]: JSON.parse(style) } });
            seat = -1;
            spot = null;
            All('.mt-one', One('#mtVersions')).forEach((each) => each.classList.toggle('active', each === one));
            Show();
        });
        window.addEventListener('beforeunload', (event) => {
            const dirty = Dirty();
            if (dirty.letters.length + dirty.styles.length > 0) event.preventDefault();
        });
    }

    // 打開：要到每一封和樣子，信的外框好了就畫第一封（網址帶著哪一封就是那一封）
    async function Start() {
        const got = await Load();
        if (!got) {
            says.textContent = window.Lost();
            says.className = 'mt-says sp-warn';
            return;
        }
        saved = now = got;
        at = letters.find((one) => one.code === location.hash.slice(1))?.code || letters[0].code;
        steps = [{ draft: now, at, seat, spot }];
        Letters();
        Show();
    }
    if (Doc()?.readyState === 'complete' && Doc().doctype) Start();
    else frame.addEventListener('load', Start, { once: true });
})();
