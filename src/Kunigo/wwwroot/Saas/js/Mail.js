'use strict';

// 信件（Areas/Saas/Views/Mail/Index.cshtml）：這一頁有哪些欄位、面板上有哪些動作。
// 畫面和操作都由公版（Component/StandardPage/StandardPage.js）做；這一頁只看不改，被拒、不確定的信可以重寄。
// 面板下面一半是信的內容（畫面檔裡的 #mailBodySet）：跟站台要這一封信，放進那一格，收信的人看到的樣子。
(function () {
    const root = document.getElementById('mail');
    const states = [
        { value: 'queued', label: '排著', hint: '' },
        { value: 'sending', label: '寄出中', hint: '' },
        { value: 'sent', label: '已寄出', hint: '' },
        { value: 'rejected', label: '被拒', hint: '' },
        { value: 'uncertain', label: '不確定', hint: '' }
    ];
    // 重寄：被拒的直接做；不確定的再確認一次（上一次可能其實寄到了）
    const retry = {
        rejected: [{ key: 'retry', name: '重寄', icon: 'send', type: 'go', look: 'btn-primary', stay: true }],
        uncertain: [{ key: 'retry', name: '重寄', icon: 'send', type: 'sure', look: 'btn-primary', stay: true, warn: '上一次交給寄件服務之後沒有結果，不知道對方收到了沒；重寄可能讓對方收到兩封' }]
    };

    // 面板畫好後，在欄位那一塊的下面放上信的內容：跟站台要這一封信，放進那一格
    const Body = ({ row, form }) => {
        form.querySelector('.sp-groups').after(document.getElementById('mailBodySet').content.cloneNode(true));
        fetch(root.dataset.bodyUrl + '?id=' + encodeURIComponent(row.id))
            .then((back) => back.text())
            .then((html) => { form.querySelector('#mailBody').srcdoc = html; });
    };

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'mail',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, act: root.dataset.actUrl },
        one: '信件', empty: '還沒有信件', name: 'subject', no: 'id', add: false, edit: false,
        fields: [
            { key: 'subject', name: '主旨', group: '信件', fixed: true },
            { key: 'recipient_text', name: '收件人', group: '信件', fixed: true },
            { key: 'state_text', name: '狀態', group: '信件', kind: 'pick', value: 'state', fixed: true, items: () => states, warn: (row) => Boolean(retry[row.state]) },
            { key: 'created_text', name: '排進來的時間', group: '信件', fixed: true, pri: 5 },
            { key: 'steps_text', name: '寄的過程', group: '信件', list: false, fixed: true, wide: true, lines: true }
        ],
        acts: (row) => retry[row.state] || [],
        wire: Body,
        // 還有排著、寄出中的信：資料表每 15 秒重新要一次，狀態自己變
        watch: (row) => row.state === 'queued' || row.state === 'sending'
    });
})();
