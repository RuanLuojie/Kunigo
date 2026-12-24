// 閒置登出：有人動滑鼠、打字時告訴站台，太久沒有人操作就重新打開這一頁，由站台要求重新登入
(function () {
    'use strict';

    const USED = 'kunigo_used';
    const MINUTE = 60000;

    const form = document.getElementById('FormDataStay');
    const opened = Date.now();

    // 最後一次操作的時刻：每個分頁共用，任何一個分頁有人用都算
    const Used = () => Number(localStorage.getItem(USED));
    const Idle = () => Date.now() - Math.max(Used(), opened) > form.dataset.minutes * MINUTE;

    // 有人在用：一分鐘最多告訴站台一次
    window.Stay = function () {
        if (Idle()) { location.reload(); return; }
        if (Date.now() - Used() < MINUTE) return;
        localStorage.setItem(USED, Date.now());
        fetch(form.action, { method: 'POST', body: new FormData(form), keepalive: true }).catch(() => {});
    };

    ['pointerdown', 'pointermove', 'keydown', 'wheel'].forEach((name) => document.addEventListener(name, window.Stay, { capture: true, passive: true }));

    setInterval(() => { if (Idle()) location.reload(); }, 15000);
})();
