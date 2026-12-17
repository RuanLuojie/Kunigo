'use strict';

// 註冊用信箱（Areas/Saas/Views/TestMail/Index.cshtml）：這一頁有哪些欄位、面板上有哪些動作。
// 畫面和操作都由公版（Component/StandardPage/StandardPage.js）做。
(function () {
    const root = document.getElementById('testMail');
    const states = [{ value: 'new', label: '建立中', hint: '' }, { value: 'live', label: '收信中', hint: '' }, { value: 'refused', label: 'Cloudflare 未接受', hint: '' }];

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'mailbox',
        urls: { options: root.dataset.optionsUrl, list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, act: root.dataset.actUrl },
        one: '註冊用信箱', empty: '還沒有註冊用信箱', name: 'email', no: 'id',
        fields: [
            // 信箱名稱、子網域、網域：建立後不能改，新增時才填
            { key: 'local_part', name: '信箱名稱', group: '信箱', list: false, once: true, need: true, mono: true },
            { key: 'sub', name: '子網域', group: '信箱', list: false, once: true, need: true, carry: true, mono: true, tip: '第一次用的子網域，先到 Cloudflare › Email Routing › 選網域 › Settings › Subdomains 加進去' },
            {
                key: 'zone', name: '網域', group: '信箱', kind: 'pick', list: false, once: true, need: true, carry: true,
                items: (options) => options.zones || [],
                tip: (options) => ((options.zones || []).length === 0 ? '先到監控台的設定連接 Cloudflare，才讀得到網域' : '')
            },
            // 信箱：只顯示；新增時照上面三格寫出將建立的信箱
            { key: 'email', name: '信箱', group: '信箱', fixed: true, mono: true, live: (form, row) => (row ? row.email : form.local_part && form.sub && form.zone ? form.local_part + '@' + form.sub + '.' + form.zone : '') },
            { key: 'note', name: '用途', group: '誰在用', need: true, hold: '例：測金流商的註冊' },
            { key: 'name', name: '使用人', group: '誰在用', kind: 'pick', value: 'employee_no', need: true, carry: true, items: (options) => options.people || [] },
            { key: 'state_text', name: '狀態', kind: 'pick', value: 'state', form: false, items: () => states },
            { key: 'created_text', name: '建立時間', form: false, pri: 5 }
        ],
        // 刪除：直接做，10 秒內可以復原
        acts: () => [{ key: 'delete', name: '刪除', icon: 'trash', type: 'undo', gone: true }],
        // 還在等 Cloudflare 的信箱：資料表每 15 秒重新要一次，狀態自己變
        watch: (row) => row.state === 'new'
    });
})();
