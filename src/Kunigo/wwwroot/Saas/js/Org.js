'use strict';

(function () {
    const root = document.getElementById('org');
    const token = root.querySelector('input[name="__RequestVerificationToken"]').value;
    const urls = { options: root.dataset.optionsUrl, list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, both: root.dataset.bothUrl, act: JSON.parse(root.dataset.actUrls) };

    // 送出：連不上或站台沒照格式回是 null
    const post = (url, body) => window.Ask(url, {
        method: 'POST',
        headers: { RequestVerificationToken: token, 'Content-Type': 'application/json' },
        body: JSON.stringify(body)
    }).then((back) => back && back.json()).catch(() => null);

    // 下拉選單的一項：顯示的字、後面的小字（所屬的部門）
    const item = (one) => ({ value: one.employee_no, label: one.name, hint: one.org_name || '' });
    // 部門的一項：照在第幾層往右縮排
    const dept = (one) => ({ value: one.employee_no, label: one.name, level: one.level });
    const listed = (options, type) => (options.principals || []).filter((one) => one.type === type);
    // 功能的一項：目錄、畫面和那個畫面的每一顆按鈕
    const assets = (options) => {
        const rows = options.assets || [];
        return rows.filter((one) => one.asset_type !== 'component').map((one) => ({
            value: one.code, label: one.title, level: one.depth, page: one.asset_type === 'page',
            parts: rows.filter((part) => part.asset_type === 'component' && part.parent_code === one.code).map((part) => ({ value: part.code, label: part.title }))
        }));
    };
    const states = (names) => () => names.map((one) => ({ value: one, label: one, hint: '' }));

    const no = { key: 'employee_no', name: '編號', group: '基本資料', fixed: true };
    const made = { key: 'created_text', name: '建立時間', form: false, pri: 5 };

    // 停用、刪除：一種一顆；寫了後果的先確認、要打出名稱才能按，沒寫的直接做、可以復原；已經是那個狀態的不再列
    const whose = { people: 'user', roles: 'role', depts: 'organization' }[root.dataset.kind];
    const kinds = JSON.parse(root.dataset.stops).map((one) => ({ key: one.code, name: one.name, icon: one.icon, state: one.state, gone: one.state === 'deleted', warn: JSON.parse(one.warn || '{}')[whose] }));
    const stops = (row) => kinds.filter((one) => one.state !== row.state).map((one) => ({ ...one, type: one.warn ? 'ask' : 'undo' }));
    const stopped = kinds.filter((one) => !one.gone).map((one) => one.name);

    const pages = {
        people: {
            one: '人員', empty: '還沒有人員', name: 'name', no: 'employee_no',
            both: { key: 'ready', name: '儲存並辦好', icon: 'check' },
            fields: [
                no,
                { key: 'name', name: '姓名', group: '基本資料', need: true },
                { key: 'english_name', name: '英文全名', group: '基本資料', need: true, pri: 2 },
                { key: 'org_name', name: '部門', group: '部門和角色', kind: 'pick', value: 'org_no', store: false, carry: true, resets: ['role_no'], items: (options) => listed(options, 'organization').map(dept) },
                {
                    key: 'role_name', name: '角色', group: '部門和角色', kind: 'pick', value: 'role_no', need: true, carry: true, create: true,
                    items: (options, form) => listed(options, 'role').filter((one) => !form.org_no || one.org_no === form.org_no).map(item),
                    sets: (value, options) => ({ org_no: (listed(options, 'role').find((one) => one.employee_no === value) || {}).org_no }),
                    make: async (text, form) => {
                        if (!form.org_no) return { why: '先選部門，才能新增角色' };
                        const answer = await post(urls.save, { kind: 'roles', rows: [{ id: null, name: text, org_no: form.org_no }] });
                        if (!answer || answer.kind !== 'success') return { why: answer ? answer.message : window.Lost() };
                        const found = await post(urls.list, { kind: 'roles', start: 0, length: 1, has: {}, is: {}, seek: answer.id });
                        const role = ((found || { rows: [] }).rows || []).find((one) => String(one.id) === answer.id);
                        return role ? { value: role.employee_no } : { why: '角色新增了，重新整理後再選' };
                    }
                },
                { key: 'other_role_names', name: '兼任的角色', group: '部門和角色', kind: 'many', value: 'other_role_nos', carry: true, pri: 1, items: (options, form) => listed(options, 'role').filter((one) => one.employee_no !== form.role_no).map(item) },
                { key: 'state_name', name: '狀態', kind: 'pick', form: false, items: states(['建立', '辦好', ...stopped]) },
                { key: 'email', name: '公司信箱', group: '信箱', fixed: true },
                { key: 'forward_to', name: '本人信箱', group: '信箱', need: true, pri: 3 },
                { key: 'device_count', name: '登入中裝置', kind: 'count', unit: '台', form: false, pri: 4 },
                made
            ],
            acts: (row) => [
                ...(row.state === 'created' ? [{ key: 'ready', name: '辦好', icon: 'check', type: 'go', look: 'btn-outline-secondary' }] : []),
                ...(row.state === 'ready' ? [
                    { key: 'join', name: '發設定連結', icon: 'link', type: 'go', look: 'btn-outline-secondary' },
                    { key: 'password', name: '更換密碼', icon: 'lock', type: 'sure', look: 'btn-outline-secondary', warn: '舊密碼馬上不能用，每一台裝置都登出；發一條設定連結，本人用它自己設新密碼' }
                ] : []),
                ...stops(row)
            ]
        },
        roles: {
            one: '角色', empty: '還沒有角色', name: 'name', no: 'employee_no',
            fields: [
                no,
                { key: 'name', name: '名稱', group: '基本資料', need: true },
                { key: 'org_name', name: '所屬部門', group: '基本資料', kind: 'pick', value: 'org_no', need: true, carry: true, items: (options) => listed(options, 'organization').map(dept) },
                { key: 'description', name: '說明', group: '基本資料', pri: 2 },
                { key: 'asset_names', name: '可用功能', group: '權限', kind: 'grants', value: 'asset_codes', carry: true, wide: true, blank: '沒有可用功能', pri: 1, items: assets },
                { key: 'user_count', name: '人員', kind: 'count', unit: '位', form: false },
                { key: 'state_name', name: '狀態', kind: 'pick', form: false, items: states(['啟用中', ...stopped]) },
                made
            ],
            acts: stops
        },
        depts: {
            one: '部門', empty: '還沒有部門', name: 'name', no: 'employee_no',
            fields: [
                no,
                { key: 'name', name: '名稱', group: '基本資料', need: true, indent: 'level' },
                {
                    key: 'org_name', name: '上層部門', group: '基本資料', kind: 'pick', value: 'org_no', carry: true, none: '沒有上層',
                    items: (options, form, row) => listed(options, 'organization').filter((one) => !row || !one.path.split('/').includes(row.employee_no)).map(dept)
                },
                { key: 'manager_names', name: '負責人', group: '基本資料', kind: 'many', value: 'manager_nos', carry: true, pri: 1, items: (options) => listed(options, 'user').map(item) },
                { key: 'role_count', name: '角色', kind: 'count', unit: '個', form: false, pri: 3 },
                { key: 'user_count', name: '人員', kind: 'count', unit: '位', form: false, pri: 2 },
                { key: 'state_name', name: '狀態', kind: 'pick', form: false, items: states(['啟用中', ...stopped]) },
                made
            ],
            acts: stops
        }
    };

    window.StandardPage.Start(Object.assign({ root: document.getElementById('page'), panel: document.getElementById('panel'), token, kind: root.dataset.kind, urls }, pages[root.dataset.kind]));
})();
