'use strict';

(function () {
    const input = document.getElementById('li-password');
    const hint = document.getElementById('capsHint');
    const reveal = document.querySelector('[data-reveal]');

    // 顯示密碼：按一下看得到打了什麼，再按一下收起來
    reveal.addEventListener('click', () => {
        const shown = input.type === 'password';
        input.type = shown ? 'text' : 'password';
        reveal.setAttribute('aria-label', shown ? '隱藏密碼' : '顯示密碼');
    });

    // Caps Lock 開著：密碼下面那一行寫出來
    input.addEventListener('keyup', (event) => {
        hint.textContent = event.getModifierState('CapsLock') ? 'Caps Lock 已開啟' : hint.dataset.note;
    });
})();
