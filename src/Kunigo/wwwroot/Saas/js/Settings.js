'use strict';

// 監控台的設定（Areas/Saas/Views/Watch/Index.cshtml 的設定那一邊）：自己的一件事，其他都由控制台（Component/ControlPage/ControlPage.js）做。
//   寄件服務換了種類：只送出選到的那一種的欄位（另一種的那一組 fieldset 停用）
(function () {
    const body = document.getElementById('cpBody');
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    // 寄件服務的種類選到哪個，那一個寄件服務裡另一種的欄位就停用
    const Kind = (pick) => All('fieldset[data-kind]', pick.closest('.cp-item')).forEach((one) => { one.disabled = one.dataset.kind !== pick.value; });

    body.addEventListener('change', (event) => [event.target].filter((one) => one.matches('.cp-kind')).forEach(Kind));
})();
