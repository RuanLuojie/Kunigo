'use strict';

(function () {
    const role = (name) => document.querySelector('#confirmDialog [data-confirm-role="' + name + '"]');

    // 確認：做了找不回來的事，打一次指定的字才按得下
    window.askConfirm = function (ask) {
        const dialog = document.getElementById('confirmDialog');
        const box = bootstrap.Modal.getOrCreateInstance(dialog);
        const word = role('input');
        const go = role('go');
        let agreed = false;

        ['action', 'verb', 'kind', 'target', 'note', 'more', 'word', 'act'].forEach((name) => {
            role(name).textContent = ask[name] || '';
        });
        role('more').hidden = !ask.more;
        word.value = '';
        go.disabled = true;
        word.oninput = () => { go.disabled = word.value !== ask.word; };
        word.form.onsubmit = (event) => { event.preventDefault(); agreed = true; box.hide(); };
        dialog.addEventListener('shown.bs.modal', () => word.focus(), { once: true });
        dialog.addEventListener('hidden.bs.modal', () => { if (agreed) ask.run(); }, { once: true });
        box.show();
    };
})();
