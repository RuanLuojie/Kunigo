'use strict';

// 樣品頁裡的程式：讓樣品確認在樣品上指出位置、放留言的號碼、跟上一版比、只看一張畫面
(function () {
    const { base, page, accent, ink } = document.currentScript.dataset;

    let memory = {};
    try { memory = JSON.parse(window.name) || {}; } catch { memory = {}; }
    ['localStorage', 'sessionStorage'].forEach((name) => {
        const kept = new Map(memory[name] || []);
        // 記住存的值：樣品存在瀏覽器的值記在視窗名稱裡，同一格換頁也還在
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

    // 告訴樣品確認：把這一格發生的事傳給外面的樣品確認
    const Tell = (message) => window.parent.postMessage({ design: message }, '*');

    const css = `
        figure { min-width: 0 !important; }
        .vd-gone { display: none !important; }
        .vd-flat { height: 0 !important; min-height: 0 !important; margin-block: 0 !important; padding-block: 0 !important; border: 0 !important; overflow: hidden !important; visibility: hidden !important; }
        .vd-path { display: block !important; }
        .vd-mid { width: fit-content !important; margin-inline: auto !important; }
        .vd-point, .vd-point * { cursor: crosshair !important; }
        .vd-here { outline: 2px solid ${accent} !important; outline-offset: 4px !important; }
        #vdPins { position: absolute; top: 0; left: 0; z-index: 2147483647; }
        #vdPins button { all: unset; box-sizing: border-box; position: absolute; width: 24px; height: 24px; margin: -12px 0 0 -12px; border: 2px solid #fff; border-radius: 12px; background: ${accent}; color: ${ink === 'light' ? '#fff' : '#000'};
            font: 600 11px/20px ui-monospace, Consolas, monospace; text-align: center; cursor: pointer; }
        #vdPins button[data-done="true"] { background: #62666a; color: #fff; }
        #vdPins button[data-on="true"], #vdPins button:focus-visible { outline: 3px solid ${accent}; outline-offset: 2px; }`;

    let shots = [];
    let pins = [];
    let on = 0;
    let host = null;

    // 找出畫面：這一頁有幾張畫面、各叫什麼，沒有分張的整頁算一張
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

    // 畫面的特徵：一張畫面每一個元素是什麼、寫什麼字、什麼顏色和大小，兩版一樣就是沒改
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

    // 只看一張：選到的那一張畫面留著，其他的收起來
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

    // 自己的字：一個元素直接寫在上面的字，認出留言指的是哪一個東西
    const Own = (one) => [...one.childNodes].filter((node) => node.nodeType === 3).map((node) => node.textContent.trim()).join(' ').slice(0, 40);
    // 記下指的東西：把指的元素寫成路、字和位置，存進留言
    const Spot = (one, x, y) => {
        const way = [];
        for (let node = one; node !== document.body; node = node.parentElement) way.unshift([...node.parentElement.children].indexOf(node));
        return JSON.stringify({ way, tag: one.tagName, text: Own(one), x, y });
    };
    // 找回指的東西：照記下來的路和字找回留言指的那一個元素
    const Aim = (pin, shot) => {
        if (!pin.spot) return null;
        const { way, tag, text, x, y } = JSON.parse(pin.spot);
        const found = way.reduce((node, at) => node && node.children[at], document.body);
        if (!found || found.tagName !== tag || Own(found) !== text || !shot.box.contains(found)) return null;
        let one = found;
        while (one !== shot.box && (one.getBoundingClientRect().width < 1 || one.getBoundingClientRect().height < 1)) one = one.parentElement;
        return { one, x, y };
    };
    // 捲走了沒有：一個位置是不是被捲到看不到的地方
    const Away = (one, left, top) => {
        for (let node = one.parentElement; node && node !== document.body && node !== document.documentElement; node = node.parentElement) {
            const box = node.getBoundingClientRect();
            if (getComputedStyle(node).overflow !== 'visible' && (left < box.left - 1 || left > box.right + 1 || top < box.top - 1 || top > box.bottom + 1)) return true;
        }
        return false;
    };

    // 放號碼：每一則留言的號碼放在它指的東西上，看不到時不畫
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
    // 畫號碼：把每一則留言的號碼放到樣品上，按了告訴樣品確認是哪一則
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
    // 選一則：亮起那一則的號碼，捲到它指的地方
    const Go = (id) => {
        on = id;
        [...host.children].forEach((dot, at) => { dot.dataset.on = String(pins[at].id === id); });
        const pin = pins.find((one) => one.id === id);
        const shot = pin && shots.find((one) => one.name === pin.screen);
        const aim = shot && Aim(pin, shot);
        if (aim) aim.one.scrollIntoView({ block: 'center', inline: 'nearest' });
        Place();
        const dot = [...host.children][pins.findIndex((one) => one.id === id)];
        if (dot && !dot.hidden) window.scrollTo({ top: parseFloat(dot.style.top) - window.innerHeight / 2, left: parseFloat(dot.style.left) - window.innerWidth / 2 });
    };

    let pointing = false;
    // 點到哪一張：找出點的地方在哪一張畫面
    const Under = (event) => shots.find((one) => one.box.contains(event.target)) || null;
    // 指出位置：打開、關上在樣品上指位置的狀態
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
        // 位置比例：點的地方在一個框裡的比例，0 到 1
        const part = (value, from, size) => Math.min(1, Math.max(0, (value - from) / size));
        Point(false);
        const own = event.target.getBoundingClientRect();
        Tell({ do: 'picked', screen: shot.name, spot: Spot(event.target, part(event.clientX, own.left, own.width), part(event.clientY, own.top, own.height)), x: part(event.clientX, box.left, box.width), y: part(event.clientY, box.top, box.height) });
    }, { capture: true, passive: false }));
    ['pointerdown', 'pointermove', 'keydown', 'wheel'].forEach((name) => window.addEventListener(name, () => Tell({ do: 'stay' }), { capture: true, passive: true }));
    window.addEventListener('pointermove', (event) => {
        if (!pointing || shots.length < 2) return;
        const shot = Under(event);
        shots.forEach((one) => one.face.classList.toggle('vd-here', one === shot));
    }, true);
    window.addEventListener('keydown', (event) => { if (pointing && event.key === 'Escape') { Point(false); Tell({ do: 'cancel' }); } }, true);

    let own = false;
    window.addEventListener('keydown', () => { own = pointing || [...document.querySelectorAll('dialog[open], [role="dialog"], .modal.show, .offcanvas.show, .dropdown-menu.show')].some((one) => one.checkVisibility({ visibilityProperty: true })); }, true);
    window.addEventListener('keydown', (event) => { if (event.key === 'Escape' && !own && !event.defaultPrevented) Tell({ do: 'leave' }); });

    window.addEventListener('click', (event) => {
        const link = event.target.closest && event.target.closest('a[href]');
        if (!link || event.defaultPrevented) return;
        if (!/^https?:/i.test(link.href)) return;
        link.target = link.href.startsWith(new URL(base, window.location.href).href) ? '_self' : '_blank';
    });

    window.addEventListener('message', (event) => {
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
