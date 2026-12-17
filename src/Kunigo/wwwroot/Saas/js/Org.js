'use strict';

// 組織與人員（Areas/Saas/Views/Org/Index.cshtml）：人員、角色、部門三頁各自的欄位和動作。
// 畫面和操作都由公版（Component/StandardPage/StandardPage.js）做，這裡只寫每一頁有哪些欄位、面板上有哪些動作。
(function () {
    const root = document.getElementById('org');
    const token = root.querySelector('input[name="__RequestVerificationToken"]').value;
    const urls = { options: root.dataset.optionsUrl, list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, act: root.dataset.actUrl };

    // 送出：連不上或站台沒照格式回是 null
    const post = (url, body) => fetch(url, {
        method: 'POST',
        headers: { RequestVerificationToken: token, 'Content-Type': 'application/json' },
        body: JSON.stringify(body)
    }).then((response) => (response.ok && !response.redirected ? response.json() : null)).catch(() => null);

    // 下拉選單的一項：顯示的字、後面的小字（所屬的部門）
    const item = (one) => ({ value: one.value, label: one.label, hint: one.hint });
    const states = (names) => () => names.map((one) => ({ value: one, label: one, hint: '' }));

    // 三頁都有的欄位
    const no = { key: 'employee_no', name: '編號', group: '基本資料', fixed: true };
    const made = { key: 'created_text', name: '建立時間', form: false, pri: 5 };

    // 停用、刪除：先確認，要打出名稱才能按
    const suspend = (warn) => ({ key: 'suspend', name: '停用', icon: 'ban', type: 'ask', warn });
    const stopped = (row) => row.state === 'suspended';

    const pages = {
        people: {
            one: '人員', empty: '還沒有人員', name: 'name', no: 'employee_no',
            fields: [
                no,
                { key: 'name', name: '姓名', group: '基本資料', need: true },
                { key: 'english_name', name: '英文全名', group: '基本資料', need: true, pri: 2 },
                // 部門不存：人員的部門就是主要角色所屬的部門，這一格只用來列出那個部門的角色
                { key: 'org_name', name: '部門', group: '部門和角色', kind: 'pick', value: 'org_no', store: false, carry: true, resets: ['role_no'], items: (options) => (options.orgs || []).map(item) },
                {
                    key: 'role_name', name: '角色', group: '部門和角色', kind: 'pick', value: 'role_no', need: true, carry: true, create: true,
                    items: (options, form) => (options.roles || []).filter((one) => !form.org_no || one.org === form.org_no).map(item),
                    sets: (value, options) => ({ org_no: ((options.roles || []).find((one) => one.value === value) || {}).org }),
                    // 打字新增角色：新增在選的那個部門底下，回新角色的編號
                    make: async (text, form) => {
                        if (!form.org_no) return { why: '先選部門，才能新增角色' };
                        const answer = await post(urls.save, { kind: 'roles', rows: [{ id: 0, name: text, org_no: form.org_no }] });
                        if (!answer || answer.kind !== 'success') return { why: answer ? answer.message : '連不上站台，等一下再試一次' };
                        const found = await post(urls.list, { kind: 'roles', start: 0, length: 1, has: {}, is: {}, seek: answer.id });
                        const role = ((found || { rows: [] }).rows || []).find((one) => one.id === answer.id);
                        return role ? { value: role.employee_no } : { why: '角色新增了，重新整理後再選' };
                    }
                },
                { key: 'other_role_names', name: '兼任的角色', group: '部門和角色', kind: 'many', value: 'other_role_nos', carry: true, pri: 1, items: (options, form) => (options.roles || []).filter((one) => one.value !== form.role_no).map(item) },
                { key: 'state_name', name: '狀態', kind: 'pick', form: false, items: states(['建立', '辦好', '停用']) },
                { key: 'email', name: '公司信箱', group: '信箱', fixed: true },
                { key: 'forward_to', name: '本人信箱', group: '信箱', need: true, pri: 3 },
                { key: 'device_count', name: '登入著的裝置', kind: 'count', unit: '台', form: false, pri: 4 },
                made
            ],
            acts: (row) => [
                ...(row.state === 'created' ? [{ key: 'ready', name: '辦好', icon: 'check', type: 'go', look: 'btn-outline-secondary' }] : []),
                ...(row.state === 'ready' ? [
                    { key: 'join', name: '發加入碼', icon: 'key', type: 'code', look: 'btn-outline-secondary' },
                    { key: 'password', name: '更換密碼', icon: 'lock', type: 'sure', look: 'btn-outline-secondary', warn: '新密碼寄到本人信箱，畫面上不顯示；舊密碼馬上不能用，每一台裝置要用新密碼重新登入' }
                ] : []),
                ...(stopped(row) ? [] : [suspend('每一台裝置馬上登出、不能再登入，會寄一封停用通知信到本人信箱；不能恢復')]),
                { key: 'delete', name: '刪除', icon: 'trash', type: 'ask', gone: true, warn: '每一台裝置馬上登出、不能再登入，會寄一封刪除通知信到本人信箱；不能恢復' }
            ]
        },
        roles: {
            one: '角色', empty: '還沒有角色', name: 'name', no: 'employee_no',
            fields: [
                no,
                { key: 'name', name: '名稱', group: '基本資料', need: true },
                { key: 'org_name', name: '所屬部門', group: '基本資料', kind: 'pick', value: 'org_no', need: true, carry: true, items: (options) => (options.orgs || []).map(item) },
                { key: 'description', name: '說明', group: '基本資料', pri: 2 },
                { key: 'asset_names', name: '能用的功能', group: '權限', kind: 'grants', value: 'asset_codes', carry: true, wide: true, blank: '沒有能用的功能', pri: 1, items: (options) => options.assets || [] },
                { key: 'user_count', name: '人員', kind: 'count', unit: '位', form: false },
                { key: 'state_name', name: '狀態', kind: 'pick', form: false, items: states(['啟用中', '停用']) },
                made
            ],
            acts: (row) => [
                ...(stopped(row) ? [] : [suspend('它給的功能不再算；不能恢復')]),
                { key: 'delete', name: '刪除', icon: 'trash', type: 'undo', gone: true }
            ]
        },
        depts: {
            one: '部門', empty: '還沒有部門', name: 'name', no: 'employee_no',
            fields: [
                no,
                { key: 'name', name: '名稱', group: '基本資料', need: true, indent: 'level' },
                // 上層部門：自己和自己底下的部門不在選項裡
                {
                    key: 'org_name', name: '上層部門', group: '基本資料', kind: 'pick', value: 'org_no', carry: true, none: '沒有上層',
                    items: (options, form, row) => (options.orgs || []).filter((one) => !row || !one.path.split('/').includes(row.employee_no)).map(item)
                },
                { key: 'manager_names', name: '負責人', group: '基本資料', kind: 'many', value: 'manager_nos', carry: true, pri: 1, items: (options) => (options.people || []).map(item) },
                { key: 'role_count', name: '角色', kind: 'count', unit: '個', form: false, pri: 3 },
                { key: 'user_count', name: '人員', kind: 'count', unit: '位', form: false, pri: 2 },
                { key: 'state_name', name: '狀態', kind: 'pick', form: false, items: states(['啟用中', '停用']) },
                made
            ],
            acts: (row) => [
                ...(stopped(row) ? [] : [suspend('它給的功能不再算；不能恢復')]),
                { key: 'delete', name: '刪除', icon: 'trash', type: 'undo', gone: true }
            ]
        }
    };

    window.StandardPage.Start(Object.assign({ root: document.getElementById('page'), panel: document.getElementById('panel'), token, kind: root.dataset.kind, urls }, pages[root.dataset.kind]));
})();
