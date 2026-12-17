'use strict';

// 刪除確認：標記在 Areas/Saas/Views/Shared/_Confirm.cshtml，樣子全是 Bootstrap 的。

(function () {
    // 你正在「verb」kind target note；more 是連帶影響（沒有就不佔一行）；輸入 word 才按得下 act。
    window.askConfirm = function (ask) {
        const dialog = document.getElementById('confirmDialog');
        const role = (name) => dialog.querySelector('[data-confirm-role="' + name + '"]');
        const word = role('input');
        const go = role('go');

        ['action', 'verb', 'kind', 'target', 'note', 'more', 'word', 'act'].forEach((name) => {
            role(name).textContent = ask[name] || '';
        });
        role('more').hidden = !ask.more;
        word.value = '';
        go.disabled = true;
        word.oninput = () => { go.disabled = word.value !== ask.word; };
        word.onkeydown = (event) => {
            [event.key === 'Enter' && !go.disabled].filter((ready) => ready).forEach(() => go.click());
        };
        go.onclick = () => {
            bootstrap.Modal.getOrCreateInstance(dialog).hide();
            ask.run();
        };
        dialog.addEventListener('shown.bs.modal', () => word.focus(), { once: true });
        bootstrap.Modal.getOrCreateInstance(dialog).show();
    };
})();
