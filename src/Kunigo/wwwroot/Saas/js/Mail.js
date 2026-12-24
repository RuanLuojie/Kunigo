'use strict';

// 信件頁：讓 IT 看每一封信寄得怎樣，寄不出去的重寄
(function () {
    const root = document.getElementById('mail');
    const states = [
        { value: 'queued', label: '排著', hint: '' },
        { value: 'sending', label: '寄出中', hint: '' },
        { value: 'sent', label: '已寄出', hint: '' },
        { value: 'rejected', label: '被拒', hint: '' },
        { value: 'uncertain', label: '不確定', hint: '' }
    ];
    const retry = {
        rejected: [{ key: 'retry', name: '重寄', icon: 'send', type: 'go', look: 'btn-primary', stay: true }],
        uncertain: [{ key: 'retry', name: '重寄', icon: 'send', type: 'sure', look: 'btn-primary', stay: true, warn: root.dataset.twice.trim() }]
    };

    // 信的內容：面板畫好後在欄位下面放上這一封信
    const Body = ({ row, form }) => {
        form.querySelector('.sp-groups').after(document.getElementById('mailBodySet').content.cloneNode(true));
        window.Ask(root.dataset.bodyUrl + '?id=' + encodeURIComponent(row.id))
            .then((back) => (back ? back.text() : window.Lost()))
            .then((html) => { form.querySelector('#mailBody').srcdoc = html; });
    };

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'mail',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, act: JSON.parse(root.dataset.actUrls) },
        one: '信件', empty: '還沒有信件', name: 'subject', no: 'id', add: false, edit: false,
        fields: [
            { key: 'subject', name: '主旨', group: '信件', fixed: true },
            { key: 'recipient_text', name: '收件人', group: '信件', fixed: true },
            { key: 'state_text', name: '狀態', group: '信件', kind: 'pick', value: 'state', fixed: true, items: () => states, warn: (row) => Boolean(retry[row.state]) },
            { key: 'created_text', name: '排入時間', group: '信件', fixed: true, pri: 5 },
            { key: 'steps_text', name: '寄送過程', group: '信件', list: false, fixed: true, wide: true, lines: true }
        ],
        acts: (row) => retry[row.state] || [],
        wire: Body,
        watch: (row) => row.state === 'queued' || row.state === 'sending'
    });
})();
