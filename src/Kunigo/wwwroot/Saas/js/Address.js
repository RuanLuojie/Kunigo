'use strict';

(function () {
    // 檢查網域：先跟站台拿這一次檢查的代碼，再從這台瀏覽器走一遍表單裡的站台網址；走不到也照樣往下，結果由站台判斷
    window.WalkAddress = async function (form) {
        const site = form.querySelector('[data-role="site"]');
        const data = new FormData();
        data.set('__RequestVerificationToken', form.elements.__RequestVerificationToken.value);
        data.set('site', site.value.trim());

        try {
            const back = await fetch(form.dataset.walk, { method: 'POST', body: data, signal: AbortSignal.timeout(10000) });
            const { code } = await back.json();
            await fetch(site.value.trim().replace(/\/+$/, '') + '/door?code=' + code, { headers: { 'X-Forwarded-For': '192.0.2.1' }, credentials: 'omit', cache: 'no-store', signal: AbortSignal.timeout(10000) });
        } catch {
            // 走不到：站台沒有收到，就是用這個網址進不了站台
        }
    };

    // 站台網址就是現在開的這一個：開始使用 Kunigo 那一頁
    document.querySelectorAll('[data-role="site"][data-here]').forEach((one) => { one.value = window.location.origin; });

    // 打開頁面就檢查：管得到設定的人登入之後的第一頁
    document.querySelectorAll('form[data-walk-on="open"]').forEach(window.WalkAddress);
})();
