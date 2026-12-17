'use strict';

// Design 那一頁中間那一格裡面的程式：站台把客戶的 Design 送出去時，放在它的最前面。
// 那一格是隔離的（sandbox），碰不到站台的登入和資料，只用訊息跟外面的 Design.js 講話。
// 這支程式的標籤上：data-base 是這一版樣品的網址開頭，data-page 是現在這一頁的檔（空的是樣品裡沒有這一頁）。
// 一張畫面是一個有 figcaption 的 figure，名稱就是 figcaption 的字；一張都沒有時整頁算一張，名稱是空的。
// 收到的：show 只留一張（空的是全部）、point 要不要指出位置、pins 每一則留言的號碼和位置、go 捲到一個號碼、again 清掉填過的資料回到一頁
// 送出的：ready 這是哪一頁、有哪幾張畫面和每一張的特徵（拿來跟上一版比）、picked 指了哪裡、pin 按了哪一個號碼、cancel 指位置時按了 Esc、leave 平常按了 Esc
(function () {
    const { base, page } = document.currentScript.dataset;

    // 隔離的頁用不了瀏覽器的儲存，用到的 Design 會停住：換成記在這一格的名字裡，換頁還在，這一格關掉就沒有
    let memory = {};
    try { memory = JSON.parse(window.name) || {}; } catch { memory = {}; }
    ['localStorage', 'sessionStorage'].forEach((name) => {
        const kept = new Map(memory[name] || []);
        const Keep = () => { memory[name] = [...kept]; window.name = JSON.stringify(memory); };
        Object.defineProperty(window, name, { value: {
            getItem: (key) => (kept.has(String(key)) ? kept.get(String(key)) : null),
            setItem: (key, value) => { kept.set(String(key), String(value)); Keep(); },
            removeItem: (key) => { kept.delete(String(key)); Keep(); },
            clear: () => { kept.clear(); Keep(); },
            key: (at) => [...kept.keys()][at] || null,
            get length() { return kept.size; }
        } });
    });

    const Tell = (message) => window.parent.postMessage({ design: message }, '*');

    // 每一張最窄可以到 0：畫面照格子的寬縮放的 Design，變窄時才縮得回來
    const css = `
        figure { min-width: 0 !important; }
        .vd-gone { display: none !important; }
        .vd-flat { height: 0 !important; min-height: 0 !important; margin-block: 0 !important; padding-block: 0 !important; border: 0 !important; overflow: hidden !important; visibility: hidden !important; }
        .vd-path { display: block !important; }
        .vd-mid { width: fit-content !important; margin-inline: auto !important; }
        .vd-point, .vd-point * { cursor: crosshair !important; }
        .vd-here { outline: 2px solid #2c5fa8 !important; outline-offset: 4px !important; }
        #vdPins { position: absolute; top: 0; left: 0; z-index: 2147483647; }
        #vdPins button { all: unset; box-sizing: border-box; position: absolute; width: 24px; height: 24px; margin: -12px 0 0 -12px; border: 2px solid #fff; border-radius: 12px; background: #2c5fa8; color: #fff;
            font: 600 11px/20px ui-monospace, Consolas, monospace; text-align: center; cursor: pointer; }
        #vdPins button[data-done="true"] { background: #62666a; }
        #vdPins button[data-on="true"], #vdPins button:focus-visible { outline: 3px solid #2c5fa8; outline-offset: 2px; }`;

    let shots = [];
    let pins = [];
    let on = 0;
    let host = null;

    const Shots = () => {
        const seen = {};
        const found = [...document.querySelectorAll('figure')].filter((box) => box.querySelector('figcaption')).map((box) => {
            const cap = box.querySelector('figcaption');
            const name = cap.textContent.trim();
            seen[name] = (seen[name] || 0) + 1;
            return { name: seen[name] > 1 ? name + ' ' + seen[name] : name, box, face: [...box.children].find((one) => one !== cap) || box };
        });
        return found.length > 0 ? found : [{ name: '', box: document.body, face: document.body }];
    };

    // 一張畫面的特徵：每一個元素是什麼、寫什麼字、什麼顏色和大小；兩版的特徵一樣就是沒改
    const Sign = (face) => {
        const text = [face, ...face.querySelectorAll('*')].map((one) => {
            const look = getComputedStyle(one);
            const own = [...one.childNodes].filter((node) => node.nodeType === 3).map((node) => node.textContent.trim()).join(' ');
            return [one.tagName, own, one.getAttribute('class'), one.getAttribute('placeholder'), one.getAttribute('src'), one.getAttribute('d'), one.value, look.color, look.backgroundColor, look.fontSize, look.fontWeight, look.borderColor, look.borderRadius, look.padding].join('|');
        }).join('\n');
        let sum = 5381;
        for (let at = 0; at < text.length; at += 1) sum = ((sum * 33) ^ text.charCodeAt(at)) >>> 0;
        return String(sum);
    };

    // 只留一張：其他畫面收成沒有高度（寬度還在，Design 自己照格子的寬縮放時才量得到），不是畫面的收起來
    const Show = (name) => {
        document.querySelectorAll('.vd-gone, .vd-flat, .vd-path, .vd-mid').forEach((one) => one.classList.remove('vd-gone', 'vd-flat', 'vd-path', 'vd-mid'));
        const shot = shots.find((one) => one.name === name && name !== '');
        if (shot) {
            for (let node = shot.box; node !== document.body && node.parentElement; node = node.parentElement) {
                [...node.parentElement.children].filter((one) => one !== node && !/^(SCRIPT|STYLE|TEMPLATE)$/.test(one.tagName)).forEach((one) => {
                    const holds = shots.some((other) => one.contains(other.box));
                    one.classList.add(holds ? 'vd-flat' : 'vd-gone');
                });
                if (node.parentElement !== document.body) node.parentElement.classList.add('vd-path');
            }
        }
        window.dispatchEvent(new Event('resize'));
        if (shot) {
            const inner = shot.face.firstElementChild;
            if (inner && shot.face.children.length === 1 && inner.getBoundingClientRect().width < shot.face.getBoundingClientRect().width * 0.98) shot.face.classList.add('vd-mid');
        }
        window.scrollTo(0, 0);
        Place();
    };

    // 指的是哪一個東西：從 body 一層一層數下去的路、它上面的字、指在它的哪裡；寬度變了、排法換了，號碼還跟著它
    const Own = (one) => [...one.childNodes].filter((node) => node.nodeType === 3).map((node) => node.textContent.trim()).join(' ').slice(0, 40);
    const Spot = (one, x, y) => {
        const way = [];
        for (let node = one; node !== document.body; node = node.parentElement) way.unshift([...node.parentElement.children].indexOf(node));
        return JSON.stringify({ way, tag: one.tagName, text: Own(one), x, y });
    };
    // 照記下來的找回那個東西；這一版沒有了就是空的，它現在沒有出現時用包著它、看得到的那一層
    const Aim = (pin, shot) => {
        if (!pin.spot) return null;
        const { way, tag, text, x, y } = JSON.parse(pin.spot);
        const found = way.reduce((node, at) => node && node.children[at], document.body);
        if (!found || found.tagName !== tag || Own(found) !== text || !shot.box.contains(found)) return null;
        let one = found;
        while (one !== shot.box && (one.getBoundingClientRect().width < 1 || one.getBoundingClientRect().height < 1)) one = one.parentElement;
        return { one, x, y };
    };
    // 這個位置被捲到看不到的地方了
    const Away = (one, left, top) => {
        for (let node = one.parentElement; node && node !== document.body && node !== document.documentElement; node = node.parentElement) {
            const box = node.getBoundingClientRect();
            if (getComputedStyle(node).overflow !== 'visible' && (left < box.left - 1 || left > box.right + 1 || top < box.top - 1 || top > box.bottom + 1)) return true;
        }
        return false;
    };

    // 號碼放在它指的東西上，找不到那個東西就放在那一張的同一個比例；那一張現在沒有出現、捲走了時不畫
    const Place = () => {
        if (!host) return;
        [...host.children].forEach((dot, at) => {
            const shot = shots.find((one) => one.name === pins[at].screen);
            const box = shot ? shot.face.getBoundingClientRect() : { width: 0, height: 0 };
            dot.hidden = box.width < 1 || box.height < 1 || shot.box.closest('.vd-flat') !== null;
            const aim = dot.hidden ? null : Aim(pins[at], shot);
            const { x, y } = aim || pins[at];
            const on = aim ? aim.one.getBoundingClientRect() : box;
            const left = on.left + x * on.width;
            const top = on.top + y * on.height;
            dot.style.display = dot.hidden || (aim && Away(aim.one, left, top)) ? 'none' : 'block';
            dot.style.left = left + window.scrollX + 'px';
            dot.style.top = top + window.scrollY + 'px';
        });
    };
    const Pins = (rows) => {
        pins = rows;
        host.replaceChildren(...rows.map((row) => {
            const dot = document.createElement('button');
            dot.type = 'button';
            dot.textContent = row.no;
            dot.title = '留言 ' + row.no;
            dot.dataset.done = String(row.done);
            dot.dataset.on = String(row.id === on);
            dot.addEventListener('click', () => Tell({ do: 'pin', id: row.id }));
            return dot;
        }));
        Place();
    };
    const Go = (id) => {
        on = id;
        [...host.children].forEach((dot, at) => { dot.dataset.on = String(pins[at].id === id); });
        const pin = pins.find((one) => one.id === id);
        const shot = pin && shots.find((one) => one.name === pin.screen);
        const aim = shot && Aim(pin, shot);
        // 在自己會捲的清單裡：先把那個清單捲到它
        if (aim) aim.one.scrollIntoView({ block: 'center', inline: 'nearest' });
        Place();
        const dot = [...host.children][pins.findIndex((one) => one.id === id)];
        if (dot && !dot.hidden) window.scrollTo({ top: parseFloat(dot.style.top) - window.innerHeight / 2, left: parseFloat(dot.style.left) - window.innerWidth / 2 });
    };

    // 指出位置：這時候按的不會碰到 Design 自己的按鈕
    let pointing = false;
    const Under = (event) => shots.find((one) => one.box.contains(event.target)) || null;
    const Point = (want) => {
        pointing = want;
        document.documentElement.classList.toggle('vd-point', want);
        document.querySelectorAll('.vd-here').forEach((one) => one.classList.remove('vd-here'));
    };
    ['pointerdown', 'pointerup', 'mousedown', 'mouseup', 'touchstart', 'touchend', 'click', 'dblclick', 'submit', 'change'].forEach((name) => window.addEventListener(name, (event) => {
        if (!pointing) return;
        event.stopImmediatePropagation();
        if (!name.startsWith('touch')) event.preventDefault();
        if (name !== 'click') return;
        const shot = Under(event);
        if (!shot) return;
        const box = shot.face.getBoundingClientRect();
        const part = (value, from, size) => Math.min(1, Math.max(0, (value - from) / size));
        Point(false);
        const own = event.target.getBoundingClientRect();
        Tell({ do: 'picked', screen: shot.name, spot: Spot(event.target, part(event.clientX, own.left, own.width), part(event.clientY, own.top, own.height)), x: part(event.clientX, box.left, box.width), y: part(event.clientY, box.top, box.height) });
    }, { capture: true, passive: false }));
    window.addEventListener('pointermove', (event) => {
        if (!pointing || shots.length < 2) return;
        const shot = Under(event);
        shots.forEach((one) => one.face.classList.toggle('vd-here', one === shot));
    }, true);
    window.addEventListener('keydown', (event) => { if (pointing && event.key === 'Escape') { Point(false); Tell({ do: 'cancel' }); } }, true);

    // 平常按 Esc：Design 自己沒有開著的對話框、選單可以關時，才告訴外面
    let own = false;
    window.addEventListener('keydown', () => { own = pointing || [...document.querySelectorAll('dialog[open], [role="dialog"], .modal.show, .offcanvas.show, .dropdown-menu.show')].some((one) => one.checkVisibility({ visibilityProperty: true })); }, true);
    window.addEventListener('keydown', (event) => { if (event.key === 'Escape' && !own && !event.defaultPrevented) Tell({ do: 'leave' }); });

    // Design 裡的連結：樣品自己的頁在這一格裡換，外面的網址另開分頁（不然這一格會整個換掉）
    window.addEventListener('click', (event) => {
        const link = event.target.closest && event.target.closest('a[href]');
        if (!link || event.defaultPrevented) return;
        if (!/^https?:/i.test(link.href)) return;
        link.target = link.href.startsWith(new URL(base, window.location.href).href) ? '_self' : '_blank';
    });

    window.addEventListener('message', (event) => {
        // 直接打開這一頁時外面沒有 Design.js，收到的是自己送的
        if (window.parent === window || event.source !== window.parent || !event.data || !event.data.design || !host) return;
        const ask = event.data.design;
        ({ show: () => Show(ask.screen), point: () => Point(ask.on), pins: () => Pins(ask.rows), go: () => Go(ask.id), again: () => { window.name = ''; window.location.replace(ask.to); } })[ask.do]();
    });

    window.addEventListener('load', () => setTimeout(() => {
        const style = document.createElement('style');
        style.textContent = css;
        host = document.createElement('div');
        host.id = 'vdPins';
        document.documentElement.append(style, host);
        shots = Shots();
        Tell({ do: 'ready', page: decodeURIComponent(page), screens: shots.map((one) => ({ name: one.name, sign: Sign(one.face) })) });
        setInterval(Place, 200);
        window.addEventListener('resize', Place);
    }, 50));
})();
