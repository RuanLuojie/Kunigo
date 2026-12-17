'use strict';

// 通知：樣子在 Toast.css；顯示、淡出、hover 暫停與自動收起由 Bootstrap 的 Toast 負責。

(function () {
    // kind 的值域為伺服器回的 success／info／warning／error：前面的圖示與停留多久。錯誤不自動收起，等使用者關。
    const Kinds = {
        success: { icon: 'circle-check', options: { delay: 4000 } },
        info: { icon: 'info', options: { delay: 4000 } },
        warning: { icon: 'triangle-alert', options: { delay: 7000 } },
        error: { icon: 'circle-x', options: { autohide: false } }
    };

    // 同時最多幾則。
    const LIMIT = 3;

    window.showToast = function (message, kind, action) {
        const container = document.getElementById('toast-container');
        const one = document.getElementById('toast-template').content.firstElementChild.cloneNode(true);

        one.setAttribute('data-kind', kind);
        one.querySelector('[data-toast-role="icon"]').setAttribute('data-lucide', Kinds[kind].icon);
        one.querySelector('[data-toast-role="message"]').textContent = message;

        // 帶動作的那一則露出動作鈕：按下去做那件事，這一則就收起來。
        [action].filter(step => step).forEach(step => {
            const button = one.querySelector('[data-toast-role="action"]');

            button.hidden = false;
            button.textContent = step.label;
            button.addEventListener('click', () => {
                step.run();
                bootstrap.Toast.getOrCreateInstance(one).hide();
            });
        });

        container.append(one);
        window.lucide.createIcons();
        one.addEventListener('hidden.bs.toast', () => one.remove());
        bootstrap.Toast.getOrCreateInstance(one, Kinds[kind].options).show();

        // 新的一則排在最後面；超過上限的從最舊的開始收，已經在收的那一則 Bootstrap 自己略過。
        Array.from(container.children)
            .slice(0, -LIMIT)
            .forEach(old => bootstrap.Toast.getOrCreateInstance(old).hide());
    };
})();
