(function () {
    // 站台回了：照樣交回；沒回的是 null
    window.Heard = (back) => (back instanceof Response ? back : null);
    // 沒做成的原因：站台沒回時寫給人看的那一句
    window.Lost = () => '連不上站台，等一下再試一次';

    // 送出鈕：按的那一顆；按 Enter 或程式送出的，是表單裡（或用 form 屬性掛在這張表單上）的第一顆
    const Submitter = (form, submitter) => submitter || [...form.elements].find((one) => one.type === 'submit');

    // 送出中：表單送出時標上送出中，送出鈕轉圈，送完恢復
    window.Sending = function (form, on, submitter) {
        form.setAttribute('aria-busy', String(on));
        document.querySelectorAll('[type="submit"][aria-busy="true"]').forEach((one) => {
            if (one.form !== form) return;
            one.removeAttribute('aria-busy');
            one.querySelectorAll('[data-sending]').forEach((spin) => spin.remove());
        });
        const press = on && Submitter(form, submitter);
        if (!press) return;
        press.setAttribute('aria-busy', 'true');
        press.insertAdjacentHTML('afterbegin', '<span class="spinner-border spinner-border-sm flex-shrink-0" data-sending aria-hidden="true"></span>');
    };

    document.addEventListener('submit', (event) => {
        if (event.target.getAttribute('aria-busy') !== 'true') return;
        event.preventDefault();
        event.stopImmediatePropagation();
    }, true);

    window.addEventListener('submit', (event) => {
        if (!event.defaultPrevented) window.Sending(event.target, true, event.submitter);
    });

    window.addEventListener('pageshow', (event) => {
        if (event.persisted) document.querySelectorAll('form[aria-busy="true"]').forEach((form) => window.Sending(form, false));
    });
})();
