'use strict';

// 客戶（Areas/Saas/Views/Customer/Index.cshtml）：這一頁有哪些欄位、面板上有哪些動作。
// 畫面和操作都由公版（Component/StandardPage/StandardPage.js）做；客戶和潛在客戶在同一張清單。
(function () {
    const root = document.getElementById('customer');
    const pick = (list) => list.map((one) => ({ value: one, label: one, hint: '' }));
    const kinds = pick(['PPA', 'PA']);
    const sources = pick(['接案平台', '官網洽詢', '自行開發']);

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'customer',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, act: root.dataset.actUrl },
        one: '客戶', empty: '還沒有客戶', name: 'name', no: 'id',
        fields: [
            { key: 'name', name: '名稱', group: '客戶', need: true, hold: '公司或店的名稱' },
            { key: 'kind', name: '種類', group: '客戶', kind: 'pick', fixed: true, items: () => kinds, mark: (row) => (row.kind === 'PA' ? 'solid' : 'soft'), tip: '合作兩次以上是 PA' },
            { key: 'source', name: '來源', group: '客戶', kind: 'pick', need: true, carry: true, items: () => sources },
            { key: 'want', name: '想做的項目', group: '想做的事', need: true },
            { key: 'budget', name: '預算', group: '想做的事', pri: 4 },
            { key: 'contact', name: '聯絡人', group: '聯絡方式', pri: 3 },
            { key: 'phone', name: '電話', group: '聯絡方式', list: false },
            { key: 'email', name: '信箱', group: '聯絡方式', list: false },
            { key: 'platform_no', name: '平台上的案件編號', group: '想做的事', list: false, mono: true, tip: '來源是接案平台時填' },
            { key: 'note', name: '備註', group: '想做的事', list: false, wide: true },
            { key: 'cases_text', name: '案件', group: '客戶', fixed: true, pri: 5 },
            { key: 'found_text', name: '建立時間', form: false, pri: 6 }
        ],
        // 「開新案件」：在案件清單開一張，從確認中開始走，按了先寫會發生什麼；有還沒變成訂單的案件時沒有這顆；刪除直接做，10 秒內可以復原
        acts: (row) => (row.open ? [] : [{ key: 'open', name: '開新案件', icon: 'plus', type: 'sure', look: 'btn-outline-secondary', stay: true, warn: '在「案件」開一張「' + row.want + '」，從確認中開始' }])
            .concat([{ key: 'delete', name: '刪除', icon: 'trash', type: 'undo', gone: true }])
    });
})();
