'use strict';

// 底部狀態列：標記在 Areas/Saas/Views/Shared/_Status.cshtml，樣子在 StatusBar.css。

(function () {
    // 做完一件事回一句話，停在內容區最下面，直到下一句換掉它；帶復原的那一句才露出「復原」。
    window.showStatus = function (message, undo) {
        const bar = document.querySelector('[data-status-bar]');
        const text = bar.querySelector('[data-status-role="text"]');
        const button = bar.querySelector('[data-status-role="undo"]');

        text.textContent = message;
        text.title = message;
        button.hidden = !undo;
        button.onclick = () => {
            bar.hidden = true;
            undo();
        };
        bar.hidden = false;
    };
})();
