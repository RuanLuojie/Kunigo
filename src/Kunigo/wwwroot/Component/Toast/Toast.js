'use strict';

(function () {
    const Kinds = {
        success: { icon: 'circle-check', options: { delay: 4000 } },
        info: { icon: 'info', options: { delay: 4000 } },
        warning: { icon: 'triangle-alert', options: { delay: 7000 } },
        error: { icon: 'circle-x', options: { autohide: false } }
    };

    const LIMIT = 3;

    // 通知：右下角跳一則通知，帶動作的露出動作鈕
    window.showToast = function (message, kind, action) {
        const container = document.getElementById('toast-container');
        const one = document.getElementById('toast-template').content.firstElementChild.cloneNode(true);

        one.setAttribute('data-kind', kind);
        one.querySelector('[data-toast-role="icon"]').setAttribute('data-lucide', Kinds[kind].icon);
        one.querySelector('[data-toast-role="message"]').textContent = message;

        if (action) {
            const button = one.querySelector('[data-toast-role="action"]');

            button.hidden = false;
            button.textContent = action.label;
            button.addEventListener('click', () => {
                action.run();
                bootstrap.Toast.getOrCreateInstance(one).hide();
            });
        }

        container.append(one);
        window.lucide.createIcons();
        one.addEventListener('hidden.bs.toast', () => one.remove());
        bootstrap.Toast.getOrCreateInstance(one, Kinds[kind].options).show();

        Array.from(container.children)
            .slice(0, -LIMIT)
            .forEach(old => bootstrap.Toast.getOrCreateInstance(old).hide());
    };
})();
