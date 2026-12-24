'use strict';

(function () {
    const root = document.getElementById('customer');
    const pick = (list) => list.map((one) => ({ value: one, label: one, hint: '' }));
    const kinds = pick(['PPA', 'PA']);
    // 預算滑桿停的每一格，最後一格是不限
    const money = [0, 1, 3, 5, 10, 20, 30, 50, 100, 300].map((one) => ({ value: one * 10000, label: one === 0 ? '0 ' : one + ' 萬' })).concat([{ value: null, label: '不限' }]);
    // 去案件頁的連結：進不去案件頁的人沒有
    const made = root.querySelector('a[data-made]');

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'customer',
        urls: { options: root.dataset.optionsUrl, list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, both: root.dataset.bothUrl, act: JSON.parse(root.dataset.actUrls) },
        one: '客戶', empty: '還沒有客戶', name: 'name', no: 'id',
        both: { key: 'open', name: '儲存並開案件', icon: 'plus' },
        made: made && { name: made.textContent, href: made.href },
        fields: [
            { key: 'name', name: '名稱', group: '客戶', need: true, hold: '公司或店的名稱' },
            { key: 'kind', name: '種類', group: '客戶', kind: 'pick', fixed: true, items: () => kinds, mark: (row) => (row.kind === 'PA' ? 'solid' : 'soft'), tip: '合作兩次以上是 PA' },
            { key: 'source', name: '來源', group: '客戶', kind: 'pick', need: true, carry: true, items: (options) => pick((options.sources || []).map((one) => one.name)) },
            { key: 'want', name: '想做的項目', group: '想做的事', need: true },
            { key: 'budget', name: '預算', group: '想做的事', pri: 4, stops: money, low: 'budget_low', high: 'budget_high' },
            { key: 'contact', name: '聯絡人', group: '聯絡方式', pri: 3 },
            { key: 'phone', name: '電話', group: '聯絡方式', list: false },
            { key: 'email', name: '信箱', group: '聯絡方式', list: false },
            { key: 'platform_no', name: '平台案件編號', group: '想做的事', list: false, mono: true, tip: '來源是接案平台時填' },
            { key: 'note', name: '備註', group: '想做的事', list: false, wide: true },
            { key: 'cases_text', name: '案件', group: '客戶', fixed: true, pri: 5 },
            { key: 'found_text', name: '建立時間', form: false, pri: 6 }
        ],
        acts: (row) => (row.open ? [] : [{ key: 'open', name: '開新案件', icon: 'plus', type: 'sure', look: 'btn-outline-secondary', stay: true, warn: '在「案件」開一張「' + row.want + '」，從確認中開始' }])
            .concat([{ key: 'delete', name: '刪除', icon: 'trash', type: 'undo', gone: true }])
    });
})();
