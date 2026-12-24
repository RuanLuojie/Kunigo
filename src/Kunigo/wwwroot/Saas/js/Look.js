'use strict';

(function () {
    const door = document.currentScript.dataset;

    // 站台網址是 https、用 http 打開：轉到寫著站台網址的那一頁
    if (door.site && window.location.protocol !== door.scheme + ':' && window.location.pathname !== door.page) window.location.replace(door.page);
})();
