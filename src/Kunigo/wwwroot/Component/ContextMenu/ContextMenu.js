'use strict';

(function () {
    const places = new WeakMap();

    // 收起選單：收起每一張右鍵選單
    window.CloseMenus = function () {
        document.querySelectorAll('[data-menu-toggle]').forEach((toggle) => bootstrap.Dropdown.getInstance(toggle)?.hide());
    };

    // 右鍵選單：在指定的位置打開一張選單，一次只開一張
    window.ShowMenu = function (toggle, at) {
        window.CloseMenus();
        places.set(toggle, at);
        bootstrap.Dropdown.getOrCreateInstance(toggle, {
            reference: { getBoundingClientRect: () => places.get(toggle).rect(), get contextElement() { return places.get(toggle).element; } },
            popperConfig: (defaults) => Object.assign(bootstrap.Dropdown.Default.popperConfig(defaults), { placement: places.get(toggle).placement })
        }).show();
    };
})();
