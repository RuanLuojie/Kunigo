// Submit.js｜表單送出到站台回應之前不能再送：送出鈕留在原處、圖示換成轉圈，不變灰
//
// 整頁送出的表單（頁面的程式沒有攔下來的）：送出那一下就標成送出中，換頁前再按、再按 Enter 都不送；按上一頁回來時解開。
// 頁面的程式自己送的表單：等回應時呼叫 Sending(form, true)，回應回來呼叫 Sending(form, false)。
(function () {
    // 送出鈕：按的那一顆；按 Enter 或程式送出的，是表單裡（或用 form 屬性掛在這張表單上）的第一顆
    const Submitter = (form, submitter) => submitter || form.querySelector('[type="submit"]') ||
        [form.id].filter(Boolean).map((id) => document.querySelector('[type="submit"][form="' + id + '"]'))[0] || null;

    // 標成送出中或解開：表單和送出鈕寫 aria-busy，送出鈕最前面放一個轉圈（Layout.css 照 aria-busy 收起原本的圖示）
    window.Sending = function (form, on, submitter) {
        form.setAttribute('aria-busy', String(on));
        document.querySelectorAll('[type="submit"][aria-busy="true"]').forEach((one) => {
            if (one.form !== form) return;
            one.removeAttribute('aria-busy');
            one.querySelectorAll('[data-sending]').forEach((spin) => spin.remove());
        });
        [Submitter(form, submitter)].filter((one) => on && one).forEach((one) => {
            one.setAttribute('aria-busy', 'true');
            one.insertAdjacentHTML('afterbegin', '<span class="spinner-border spinner-border-sm flex-shrink-0" data-sending aria-hidden="true"></span>');
        });
    };

    // 送出中的表單：再送出就擋下，頁面自己的程式也收不到
    document.addEventListener('submit', (event) => {
        if (event.target.getAttribute('aria-busy') !== 'true') return;
        event.preventDefault();
        event.stopImmediatePropagation();
    }, true);

    // 頁面的程式都處理完了還沒被攔下來的，就是整頁送出：標成送出中
    window.addEventListener('submit', (event) => {
        if (!event.defaultPrevented) window.Sending(event.target, true, event.submitter);
    });

    // 按上一頁回到這一頁時，瀏覽器留著的頁面還是送出中：解開
    window.addEventListener('pageshow', (event) => {
        if (event.persisted) document.querySelectorAll('form[aria-busy="true"]').forEach((form) => window.Sending(form, false));
    });
})();
