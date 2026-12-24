'use strict';

(function () {
    // 狀態列：做完一件事回一句話，能復原的露出「復原」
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
