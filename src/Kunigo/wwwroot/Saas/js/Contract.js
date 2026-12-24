'use strict';

// 合約範本的畫面：管理員放公司自己的 Word 檔，選了檔就看得到讀到哪些欄位
(function () {
    const root = document.getElementById('contract');
    let found = null;
    // 讀到的欄位：選了檔寫那個檔的，沒選寫存著的
    const read = (key) => (typed, row) => (found || row || {})[key] || '';

    // 接上選檔：選了檔就送去讀，寫出讀到的欄位和不能放的原因；可用欄位按一下複製
    const Wire = ({ form, call, box, copy, follow }) => {
        found = null;
        form.querySelector('.sp-groups > .sp-group:last-of-type').after(document.getElementById('contractMarks').content.cloneNode(true));
        const said = form.querySelector('[data-mark]').closest('.sp-group').querySelector('[role="status"]');
        form.addEventListener('click', async (event) => {
            const mark = event.target.closest('[data-mark]');
            if (!mark) return;
            await copy(mark.firstElementChild, said);
            said.textContent += ' ' + mark.textContent;
        });

        const file = box('file');
        if (!file) return;
        let turn = 0;
        // 讀檔：把選的檔送到站台，換上讀到的欄位
        const Read = async () => {
            const [one] = file.value;
            const mine = ++turn;
            if (!one || file.fault) { found = null; follow(); return; }
            const back = await call(root.dataset.readUrl, one);
            if (mine !== turn) return;
            found = back || { wrong: window.Lost() };
            follow();
        };
        file.addEventListener('change', Read);
        setTimeout(Read);
    };

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token: root.querySelector('input[name="__RequestVerificationToken"]').value,
        kind: 'contract',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, save: root.dataset.saveUrl, act: JSON.parse(root.dataset.actUrls) },
        one: '合約範本', empty: '還沒有合約範本', name: 'name', no: 'id',
        fields: [
            { key: 'name', name: '名稱', group: '範本', need: true, hold: '例：網站製作合約' },
            { key: 'file_name', value: 'file', name: '檔案', group: '範本', kind: 'file', need: true, accept: '.docx', max: 5, href: (row) => root.dataset.fileUrl + '?id=' + row.file_id, wrong: () => (found || {}).wrong || '', tip: 'Word 檔（.docx），最大 5 MB' },
            { key: 'whole_text', name: '系統欄位', group: '檔案裡的欄位', list: false, fixed: true, wide: true, live: read('whole_text') },
            { key: 'each_text', name: '項目欄位', group: '檔案裡的欄位', list: false, fixed: true, wide: true, live: read('each_text') },
            { key: 'asks_text', name: '客戶填寫欄位', group: '檔案裡的欄位', fixed: true, wide: true, pri: 3, live: read('asks_text') },
            { key: 'created_text', name: '建立時間', form: false, pri: 5 },
            { key: 'changed_text', name: '最後修改時間', form: false, pri: 4 }
        ],
        acts: () => [{ key: 'delete', name: '刪除', icon: 'trash', type: 'undo', gone: true }],
        wire: Wire
    });
})();
