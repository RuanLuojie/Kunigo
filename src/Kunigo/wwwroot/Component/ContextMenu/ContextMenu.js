'use strict';

// 選單定位：選單是頁面自己的 dropdown-menu，樣子全是 Bootstrap 的，這裡只管從哪裡打開。

(function () {
    // 選單是 Bootstrap dropdown，按鈕不露出（data-menu-toggle）；參考點換成 Popper 的虛擬元素：
    // 貼在按下的鈕，或右鍵時游標的那一點。定位、碰邊翻面、推回畫面照 Layout.js 給每一個 dropdown 的設定，這裡只換方向。
    // at：{ rect: () => DOMRect, placement, element }。
    const places = new WeakMap();

    window.CloseMenus = function () {
        // 只收已經開過的：還沒建立的不在這裡建（建立時要帶參考點）
        document.querySelectorAll('[data-menu-toggle]').forEach((toggle) => [bootstrap.Dropdown.getInstance(toggle)].filter((menu) => menu).forEach((menu) => menu.hide()));
    };

    window.ShowMenu = function (toggle, at) {
        window.CloseMenus();
        places.set(toggle, at);
        bootstrap.Dropdown.getOrCreateInstance(toggle, {
            reference: { getBoundingClientRect: () => places.get(toggle).rect(), get contextElement() { return places.get(toggle).element; } },
            popperConfig: (defaults) => Object.assign(bootstrap.Dropdown.Default.popperConfig(defaults), { placement: places.get(toggle).placement })
        }).show();
    };
})();
