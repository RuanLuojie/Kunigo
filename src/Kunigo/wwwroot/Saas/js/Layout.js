
(function () {
    'use strict';

    const COLLAPSED = 'side_collapsed';
    const RECENT = 'recent_pages';

    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => Array.from((root || document).querySelectorAll(selector));

    bootstrap.Dropdown.Default.popperConfig = (defaults) => Object.assign({}, defaults, {
        strategy: 'fixed',
        modifiers: [...defaults.modifiers, { name: 'preventOverflow', options: { padding: 8 } }]
    });

    // 跟站台要、送給站台：登入過期就重開這一頁（轉到登入頁），沒有權限了就到首頁；連不上、站台回錯誤頁是 null
    window.Ask = async function (url, options) {
        const back = await fetch(url, options).then(window.Heard, window.Heard);
        if (back?.redirected) location.reload();
        if (back?.status === 403) location.assign('/');
        return back?.ok && !back.redirected ? back : null;
    };

    // 收起選單：側邊選單收起或固定展開，這個分頁記著
    window.ToggleSide = function () {
        sessionStorage.setItem(COLLAPSED, sessionStorage.getItem(COLLAPSED) !== 'true');
        window.FitSide();
        FoldTitle();
    };

    // 放得下側邊選單：螢幕寬到選單一直排在左邊；放不下時選單從左邊滑出來，沒有收起
    const wide = window.matchMedia('(min-width: 768px)');

    // 套用收起：照這個分頁記著的收起狀態畫側邊選單
    window.FitSide = function () {
        One('#side').toggleAttribute('data-collapsed', wide.matches && sessionStorage.getItem(COLLAPSED) === 'true');
    };

    // 開關提示：收起選單那顆鈕的提示跟著現在的狀態
    function FoldTitle() {
        const title = One('#side').hasAttribute('data-collapsed') ? '固定展開選單' : '收起選單';

        One('#btnFold').title = title + '（Ctrl B）';
        One('#btnFold').setAttribute('aria-label', title);
    }

    // 功能選單裡每一頁：名稱、網址、圖示、上一層（群組底下的是群組，其他是區段）
    function Pages() {
        return All('#side a.side-item[href]').map(link => {
            const group = link.closest('details');
            const above = group && One('summary', group);

            return {
                label: link.dataset.label,
                href: link.getAttribute('href'),
                icon: One('svg', above || link),
                parent: above ? above.dataset.label : One('.side-head', link.closest('section')).textContent.trim()
            };
        });
    }

    // 最近造訪：這台裝置最近打開的頁，新的在上，最多 5 頁
    function Recent() {
        return JSON.parse(localStorage.getItem(RECENT) || '[]');
    }

    // 記最近造訪：打開的這一頁是功能選單裡的一頁，就記到最近造訪的最上面
    function SaveRecent() {
        const here = location.pathname;
        if (Pages().some(page => page.href === here)) localStorage.setItem(RECENT, JSON.stringify([here, ...Recent().filter(href => href !== here)].slice(0, 5)));
    }

    // 找頁面：打開快速搜尋的對話框
    window.OpenFinder = function () {
        const side = One('#side');
        const open = () => bootstrap.Modal.getOrCreateInstance(One('#finder')).show();
        if (!side.classList.contains('show')) { open(); return; }
        side.addEventListener('hidden.bs.offcanvas', open, { once: true });
        bootstrap.Offcanvas.getInstance(side).hide();
    };

    // 沒打字：最近造訪裡他現在還能用的頁；打字：名稱有那個字的頁。選到第一列，一列都沒有就顯示找不到。
    function Find() {
        const typed = One('#findQuery').value.trim();
        const query = typed.toLowerCase();
        const pages = Pages();
        const hits = query === ''
            ? Recent().flatMap(href => pages.filter(page => page.href === href))
            : pages.filter(page => page.label.toLowerCase().includes(query));

        One('#findList').replaceChildren(...hits.map(page => {
            const one = document.createElement('a');

            one.className = 'find-hit d-flex align-items-center gap-2 px-2 rounded text-decoration-none';
            one.href = page.href;
            one.setAttribute('role', 'option');
            one.append(page.icon.cloneNode(true), Object.assign(document.createElement('span'), { textContent: page.label }),
                Object.assign(document.createElement('span'), { className: 'text-body-secondary flex-grow-1', textContent: '— ' + page.parent }),
                Object.assign(document.createElement('i'), { className: 'find-go' }));
            one.lastChild.setAttribute('data-lucide', 'arrow-right');
            one.addEventListener('mousemove', () => Choose(one));
            return one;
        }));
        window.lucide.createIcons();

        One('#findRecent').hidden = query !== '' || hits.length === 0;
        One('#findEmpty').hidden = query === '' || hits.length > 0;
        One('#findEmptyQuery').textContent = typed;
        Choose(One('#findList a'));
    }

    // 選到的那一列：active 是樣子，aria-selected 給讀屏
    function Choose(one) {
        All('#findList a').forEach(item => {
            item.classList.toggle('active', item === one);
            item.setAttribute('aria-selected', item === one);
        });
    }

    const FindMoves = {
        ArrowDown: (at, count) => Math.min(at + 1, count - 1),
        ArrowUp: (at) => Math.max(at - 1, 0)
    };

    // 快速搜尋鍵盤：↑ ↓ 選一列，Enter 打開選到的那一頁
    function KeyInFinder(event) {
        const items = All('#findList a');
        const at = items.findIndex(item => item.classList.contains('active'));

        if (!['ArrowDown', 'ArrowUp', 'Enter'].includes(event.key)) return;
        event.preventDefault();
        if (items.length === 0) return;
        if (event.key === 'Enter') { items[at].click(); return; }

        const item = items[FindMoves[event.key](at, items.length)];
        Choose(item);
        item.scrollIntoView({ block: 'nearest' });
    }

    // 還沒有畫面的功能不帶 href：按下去說明尚未建立，不跳頁。
    function Pending(event) {
        event.preventDefault();
        window.showToast('「' + event.currentTarget.dataset.label + '」尚未建立畫面', 'info');
    }

    const Modified = {
        k: () => window.OpenFinder(),
        b: () => window.ToggleSide()
    };

    document.addEventListener('keydown', function (event) {
        const run = (event.ctrlKey || event.metaKey) && Modified[event.key.toLowerCase()];
        if (run) { event.preventDefault(); run(); }
    });

    // 我的裝置：送出核准、撤銷，做成後重開這一頁並指到那一台，沒做成在右下角寫原因
    document.addEventListener('submit', async function (event) {
        const form = event.target;
        if (!form.matches('[data-device]')) return;
        event.preventDefault();
        window.Sending(form, true, event.submitter);

        const back = await window.Ask(form.action, { method: 'POST', body: new FormData(form, event.submitter) });
        const answer = back ? await back.json() : { kind: 'error', message: window.Lost() };
        if (answer.kind === 'success') { location.assign(location.pathname + '?' + new URLSearchParams({ device: answer.id })); return; }
        window.Sending(form, false);
        window.showToast(answer.message, 'error');
    });

    // 頭像底色的色相由名字算出來：同一個名字永遠是同一個顏色。
    function Hue(name) {
        return Array.from(name).reduce((sum, one) => (sum * 31 + one.codePointAt(0)) % 360, 0);
    }

    window.AvatarHue = Hue;

    document.addEventListener('DOMContentLoaded', function () {
        FoldTitle();
        One('#btnFold').addEventListener('click', window.ToggleSide);
        One('#btnFind').addEventListener('click', window.OpenFinder);
        wide.addEventListener('change', window.FitSide);

        SaveRecent();
        One('#findQuery').addEventListener('input', Find);
        One('#findQuery').addEventListener('keydown', KeyInFinder);

        One('#finder').addEventListener('shown.bs.modal', () => {
            One('#findQuery').value = '';
            Find();
            One('#findQuery').focus();
        });

        All('#side a.side-item:not([href])').forEach(one => one.addEventListener('click', Pending));

        All('.avatar[data-name]').forEach(one => one.style.setProperty('--avatar-hue', Hue(one.dataset.name)));

        new bootstrap.Tooltip(document.body, { selector: '[data-bs-toggle="tooltip"]', delay: { show: 300, hide: 0 } });

        let last = '';
        document.addEventListener('pointerdown', (event) => { last = event.pointerType; }, true);
        document.addEventListener('keydown', () => { last = 'key'; }, true);
        document.addEventListener('show.bs.tooltip', (event) => {
            if (last === 'touch' || (last !== 'key' && window.matchMedia('(hover: none)').matches) || pressed.has(event.target)) event.preventDefault();
        });

        const pressed = new WeakSet();
        document.addEventListener('click', (event) => {
            const one = event.target.closest('[data-bs-toggle="tooltip"]');
            if (!one) return;
            pressed.add(one);
            bootstrap.Tooltip.getInstance(one)?.hide();
        }, true);
        ['mouseleave', 'focusout'].forEach((name) => document.addEventListener(name, (event) => pressed.delete(event.target), true));
    });
})();
