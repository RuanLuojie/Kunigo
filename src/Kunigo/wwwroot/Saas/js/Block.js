'use strict';

// 黑名單（Areas/Saas/Views/Block/Index.cshtml）：這一頁有哪些欄位、面板上有哪些動作。
// 畫面和操作都由公版（Component/StandardPage/StandardPage.js）做。
(function () {
    const root = document.getElementById('block');
    // 種類：like 是值的例子
    const types = [
        { value: 'ip', label: 'IP', hint: '', like: '203.0.113.7' },
        { value: 'network', label: '網段', hint: '', like: '203.0.113.0/24' },
        { value: 'country', label: '國家', hint: '', like: 'US' },
        { value: 'user_agent', label: '瀏覽器識別字', hint: '', like: 'sqlmap/1.8' },
        { value: 'path', label: '路徑', hint: '', like: '/xmlrpc.php' },
        { value: 'account', label: '帳號', hint: '', like: '99050101' },
        { value: 'target', label: '信箱', hint: '', like: 'name@example.com' },
        { value: 'email_domain', label: '信箱網域', hint: '', like: 'example.com' }
    ];
    const like = (form) => types.filter((one) => one.value === form.type).map((one) => '例：' + one.like).join('');

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'block',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, act: root.dataset.actUrl },
        one: '黑名單', empty: '目前沒有被擋的', name: 'value_text', no: 'id',
        fields: [
            // 種類、值：新增時填，之後只顯示
            { key: 'type', name: '種類', kind: 'pick', list: false, once: true, need: true, items: () => types },
            { key: 'value', name: '值', list: false, once: true, need: true, mono: true, tip: (options, form) => like(form) },
            { key: 'value_text', name: '值', fixed: true },
            { key: 'type_text', name: '種類', kind: 'pick', value: 'type', fixed: true, pri: 3, items: () => types },
            { key: 'reason', name: '為什麼擋', fixed: true, pri: 4 },
            { key: 'expires_text', name: '到期時間', kind: 'moment', value: 'expires_wall', none: '一直擋' },
            { key: 'created_text', name: '加入時間', fixed: true, pri: 5 }
        ],
        // 解除：直接做，10 秒內可以復原
        acts: () => [{ key: 'lift', name: '解除', icon: 'unlock', look: 'btn-outline-secondary', type: 'undo', gone: true }],
        // 規則隨時會擋新的、有的會到期：資料表每 15 秒重新要一次
        watch: true
    });
})();
