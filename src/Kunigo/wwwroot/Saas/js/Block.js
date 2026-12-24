'use strict';

(function () {
    const root = document.getElementById('block');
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
    const like = (form) => types.filter((one) => one.value === form.type).map((one) => '例：' + one.like).join('') || '先選種類';

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'block',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, act: JSON.parse(root.dataset.actUrls) },
        one: '黑名單', empty: '目前沒有被擋的', name: 'value_text', no: 'id',
        fields: [
            { key: 'type', name: '種類', kind: 'pick', list: false, once: true, need: true, carry: true, items: () => types },
            { key: 'value', name: '值', list: false, once: true, need: true, mono: true, tip: (options, form) => like(form) },
            { key: 'value_text', name: '值', fixed: true },
            { key: 'type_text', name: '種類', kind: 'pick', value: 'type', fixed: true, pri: 3, items: () => [...types, { value: 'sender', label: '寄件人信箱' }, { value: 'sender_domain', label: '寄件人網域' }] },
            { key: 'reason', name: '封鎖原因', fixed: true, pri: 2 },
            { key: 'expires_text', name: '到期時間', kind: 'moment', value: 'expires_wall', none: '永久', carry: true, pri: 1 },
            { key: 'count_text', name: '封鎖次數', value: 'blocked_count', fixed: true, pri: 4 },
            { key: 'place_text', name: '封鎖位置', fixed: true, pri: 5 },
            { key: 'created_text', name: '加入時間', fixed: true, pri: 6 }
        ],
        acts: () => [{ key: 'lift', name: '解除', icon: 'unlock', look: 'btn-outline-secondary', type: 'undo', gone: true }],
        watch: true
    });
})();
