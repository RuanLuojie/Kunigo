// Layout.js - 功能選單、快速搜尋與快捷鍵
// 角色面板是 Bootstrap dropdown、快速搜尋是 Bootstrap modal：開關、Esc、點外面收起都由 Bootstrap 做。

(function () {
    'use strict';

    const COLLAPSED = 'side_collapsed';
    const RECENT = 'recent_pages';

    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => Array.from((root || document).querySelectorAll(selector));

    // ── 選單與浮動面板 ──

    // 每一個 Bootstrap dropdown 都以整個畫面為界：strategy 用 fixed，不被外框裡會裁切、會捲的框裁掉；
    // 碰到邊先翻面（Popper 的 flip），再推回畫面裡，四邊留 8。
    bootstrap.Dropdown.Default.popperConfig = (defaults) => Object.assign({}, defaults, {
        strategy: 'fixed',
        modifiers: [...defaults.modifiers, { name: 'preventOverflow', options: { padding: 8 } }]
    });

    // ── 功能選單 ──

    // 電腦：收成只剩圖示的窄欄，或展開；記在這一次瀏覽，換頁照樣
    window.ToggleSide = function () {
        sessionStorage.setItem(COLLAPSED, One('#side').toggleAttribute('data-collapsed'));
        FoldTitle();
    };

    // 版面在選單後面緊接著呼叫一次，第一次畫面就是對的狀態，換頁時不會先展開再收起。
    window.FitSide = function () {
        One('#side').toggleAttribute('data-collapsed', sessionStorage.getItem(COLLAPSED) === 'true');
    };

    // 開關的提示跟著現在的狀態
    function FoldTitle() {
        const title = { true: '固定展開選單', false: '收起選單' }[One('#side').hasAttribute('data-collapsed')];

        One('#btnFold').title = title + '（Ctrl B）';
        One('#btnFold').setAttribute('aria-label', title);
    }

    // 手機：拉出或關掉整個選單
    window.ToggleMenu = function (open) {
        One('#app').toggleAttribute('data-menu', open);
    };

    // ── 快速搜尋 ──

    // 功能選單裡每一頁：名稱、網址、圖示、上一層（群組底下的是群組，其他是區段）
    function Pages() {
        return All('#side a.side-item[href]').map(link => {
            const group = link.closest('details');
            const row = [group].filter(one => one !== null).map(one => One('summary', one)).concat([link])[0];

            return {
                label: link.dataset.label,
                href: link.getAttribute('href'),
                icon: One('svg', row),
                parent: [group].filter(one => one !== null).map(one => One('summary', one).dataset.label)
                    .concat([One('.side-head', link.closest('section')).textContent.trim()])[0]
            };
        });
    }

    // 這台裝置最近打開的頁，新的在上；最多 5 頁
    function Recent() {
        return [localStorage.getItem(RECENT)].filter(one => one !== null).map(one => JSON.parse(one)).concat([[]])[0];
    }

    // 打開的這一頁是功能選單裡的一頁，就記到最近造訪的最上面
    function SaveRecent() {
        Pages().filter(page => page.href === location.pathname).forEach(page => {
            localStorage.setItem(RECENT, JSON.stringify([page.href, ...Recent().filter(href => href !== page.href)].slice(0, 5)));
        });
    }

    window.OpenFinder = function () {
        window.ToggleMenu(false);
        bootstrap.Modal.getOrCreateInstance(One('#finder')).show();
    };

    // 沒打字：最近造訪裡他現在還能用的頁；打字：名稱有那個字的頁。選到第一列，一列都沒有就顯示找不到。
    function Find() {
        const query = One('#findQuery').value.trim().toLowerCase();
        const pages = Pages();
        const recent = Recent().flatMap(href => pages.filter(page => page.href === href));
        const hits = { true: recent, false: pages.filter(page => page.label.toLowerCase().includes(query)) }[query === ''];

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
        One('#findEmptyQuery').textContent = query;
        All('#findList a').slice(0, 1).forEach(Choose);
    }

    // 選到的那一列：active 是樣子，aria-selected 給讀屏
    function Choose(one) {
        All('#findList a').forEach(item => {
            item.classList.toggle('active', item === one);
            item.setAttribute('aria-selected', item === one);
        });
    }

    // 搜尋框裡按鍵對到選到的位置；Enter 打開選到的那一頁
    const FindMoves = {
        ArrowDown: (at, count) => Math.min(at + 1, count - 1),
        ArrowUp: (at) => Math.max(at - 1, 0)
    };

    function KeyInFinder(event) {
        const items = All('#findList a');
        const at = items.findIndex(item => item.classList.contains('active'));

        [event.key].filter(key => key in FindMoves).forEach(key => {
            event.preventDefault();
            items.slice(FindMoves[key](at, items.length)).slice(0, 1).forEach(item => {
                Choose(item);
                item.scrollIntoView({ block: 'nearest' });
            });
        });

        [event.key].filter(key => key === 'Enter').forEach(() => {
            event.preventDefault();
            items.slice(at, at + 1).forEach(item => item.click());
        });
    }

    // 還沒有畫面的功能不帶 href：按下去說明尚未建立，不跳頁。
    function Pending(event) {
        event.preventDefault();
        window.showToast('「' + event.currentTarget.dataset.label + '」尚未建立畫面', 'info');
    }

    // ── 快捷鍵 ──

    // 按住 Ctrl（macOS 是 ⌘）時，按鍵對到的動作；介面上標的就是這幾個。
    const Modified = {
        k: () => window.OpenFinder(),
        b: () => window.ToggleSide()
    };

    document.addEventListener('keydown', function (event) {
        [event].filter(one => one.ctrlKey || one.metaKey)
            .map(one => one.key.toLowerCase())
            .filter(key => key in Modified)
            .forEach(key => { event.preventDefault(); Modified[key](); });

        // 手機拉出的選單按 Esc 關掉
        [event.key].filter(key => key === 'Escape').forEach(() => window.ToggleMenu(false));
    });

    // 頭像底色的色相由名字算出來：同一個名字永遠是同一個顏色。
    function Hue(name) {
        return Array.from(name).reduce((sum, one) => (sum * 31 + one.codePointAt(0)) % 360, 0);
    }

    // 頁面後來塞進去的頭像也照同一個算法上色
    window.AvatarHue = Hue;

    document.addEventListener('DOMContentLoaded', function () {
        FoldTitle();

        SaveRecent();
        One('#findQuery').addEventListener('input', Find);
        One('#findQuery').addEventListener('keydown', KeyInFinder);

        // 搜尋框打開時清掉上一次的字，游標落在框裡
        One('#finder').addEventListener('shown.bs.modal', () => {
            One('#findQuery').value = '';
            Find();
            One('#findQuery').focus();
        });

        All('#side a.side-item:not([href])').forEach(one => one.addEventListener('click', Pending));

        All('.avatar[data-name]').forEach(one => one.style.setProperty('--avatar-hue', Hue(one.dataset.name)));

        // 圖示按鈕的名字用 Bootstrap 提示框：停 300ms 才出現；掛在 body 上，後來塞進頁面的也有
        new bootstrap.Tooltip(document.body, { selector: '[data-bs-toggle="tooltip"]', delay: { show: 300, hide: 0 } });

        // 觸控時不出現提示框：最後一下是手指點的，或這台裝置沒有滑鼠移上去、最後一下也不是鍵盤；用滑鼠、用鍵盤移過來照樣出現
        let last = '';
        document.addEventListener('pointerdown', (event) => { last = event.pointerType; }, true);
        document.addEventListener('keydown', () => { last = 'key'; }, true);
        document.addEventListener('show.bs.tooltip', (event) => [event]
            .filter(() => last === 'touch' || (last !== 'key' && window.matchMedia('(hover: none)').matches) || pressed.has(event.target))
            .forEach((one) => one.preventDefault()));

        // 按了那顆按鈕就收起它的提示框：按完游標還停在上面、焦點也還在，提示框會一直蓋著；滑鼠移開、焦點離開之後再停上去照樣出現
        const pressed = new WeakSet();
        document.addEventListener('click', (event) => [event.target.closest('[data-bs-toggle="tooltip"]')].filter(Boolean).forEach((one) => {
            pressed.add(one);
            [bootstrap.Tooltip.getInstance(one)].filter(Boolean).forEach((tip) => tip.hide());
        }), true);
        ['mouseleave', 'focusout'].forEach((name) => document.addEventListener(name, (event) => [event.target]
            .filter((one) => one instanceof Element && one.matches('[data-bs-toggle="tooltip"]'))
            .forEach((one) => pressed.delete(one)), true));
    });
})();
