'use strict';

// PM（Areas/Saas/Views/Pm/Index.cshtml）：這一頁有哪些欄位、面板上有哪些動作。
// 畫面和操作都由公版（Component/StandardPage/StandardPage.js）做；一張單一列，階段決定面板上能做什麼。
// 面板下面一半是三個分頁（畫面檔裡的 #pmTalkSet）：
// 「開發對話」是 PM 和開發的人來回的每一則，PM 在這裡給簡易需求、補文件和圖片、問進度；
// 「樣品」是開發的人放上來的每一個樣品（檔案或網址），PM 在這裡拿；
// 「需求」是一個聊天框，開發的人在這裡放 PLAN：客戶在問的時候，用平常講的話打他問的事送出，問的那一句和這個案件相關的那幾段需求原文接在最下面。
(function () {
    const root = document.getElementById('pm');
    const stages = [
        { value: 'confirm', label: '確認中', hint: '' },
        { value: 'ready', label: '樣品好了', hint: '' },
        { value: 'sample', label: '已給樣品', hint: '' },
        { value: 'agreed', label: '客戶確認了', hint: '' },
        { value: 'quoted', label: '已報價', hint: '' },
        { value: 'order', label: '訂單', hint: '' },
        { value: 'cancelled', label: '已取消', hint: '' }
    ];
    // 每一步能做的事：確認中等樣品，沒有動作；樣品好了，給客戶（產生客戶的網址）；給了樣品等客戶確認，客戶在電話、LINE 裡說可以了由 PM 記下來；
    // 客戶確認了才報價，報價傳給客戶之後記下來；已報價等客戶申請，沒有動作；訂單在開發對話裡追進度
    // 確認中、訂單以外都可以退回上一階段；每個階段都可以取消這張單，已取消的只剩退回；退回、取消做了之後 10 秒內可以復原
    const stepBack = { key: 'back', name: '退回上一階段', icon: 'left', type: 'undo', look: 'btn-outline-secondary' };
    const cancel = { key: 'cancel', name: '取消這張單', icon: 'ban', type: 'undo' };
    const acts = {
        confirm: [cancel],
        ready: [stepBack, { key: 'sample', name: '給客戶', icon: 'send', type: 'sure', look: 'btn-primary', stay: true, warn: '客戶用網址就看得到這一版，網址在「樣品」分頁' }, cancel],
        sample: [stepBack, { key: 'agree', name: '客戶已確認', icon: 'check', type: 'sure', look: 'btn-outline-secondary', stay: true, warn: '客戶在電話、LINE 說可以了才按' }, cancel],
        agreed: [stepBack, { key: 'quote', name: '報價已給客戶', icon: 'check', type: 'sure', look: 'btn-primary', stay: true, warn: '報價傳給客戶之後才按，會記下編號' }, cancel],
        quoted: [stepBack, cancel],
        order: [{ key: 'chase', name: '追進度', icon: 'send', type: 'go', look: 'btn-primary', stay: true }, cancel],
        cancelled: [stepBack]
    };


    const token = root.querySelector('input[name="__RequestVerificationToken"]').value;

    // 把一句話（和選的檔案）送到站台，回來的是整段畫好的內容；連不上時回 undefined
    const Post = (url, values, files) => {
        const sent = new FormData();
        Object.entries({ __RequestVerificationToken: token, ...values }).forEach(([key, value]) => sent.append(key, value));
        files.forEach((file) => sent.append('file', file));
        return fetch(url, { method: 'POST', body: sent })
            .then((back) => [back].filter((one) => one.ok && !one.redirected).map((one) => one.text())[0])
            .catch(() => undefined);
    };

    // 開著的這個案件停在哪一個分頁、每一塊現在的內容：面板重畫時回到一樣的地方；面板收起就清掉
    let back = { id: 0, tab: '', stage: '', html: {} };
    // 開著的面板：row 是哪一個案件，Look 拿新的對話去對
    let live = null;
    const panel = document.getElementById('panel');
    panel.addEventListener('hide.bs.offcanvas', () => { back = { id: 0, tab: '', stage: '', html: {} }; live = null; });

    // 站台回的一段對話：有幾則、案件走到哪一步；功能選單「案件」右邊的數字照它換
    const Turns = (html) => {
        const part = document.createElement('template');
        part.innerHTML = html;
        const { fresh, stage } = part.content.querySelector('[data-fresh]').dataset;
        document.querySelectorAll('[data-count="Pm"]').forEach((one) => { one.textContent = fresh; });
        return { count: part.content.querySelectorAll('article').length, stage };
    };

    // 對方新寫的、新放的自己出現：每 5 秒跟站台要一次對話（開著案件時是那一個的，沒有時只拿功能選單的數字）；這一頁沒有在看時不要
    let asking = false;
    setInterval(async () => {
        if (document.hidden || asking) return;
        asking = true;
        const open = live;
        const html = await Post(root.dataset.chatUrl, { id: open ? open.row.id : 0 }, []);
        if (html !== undefined) {
            const got = Turns(html);
            if (open && open === live) await open.Look(html, got);
        }
        asking = false;
    }, 5000);

    // 面板畫好後，在欄位那一塊的下面放上三個分頁（畫面檔裡的 #pmTalkSet），一打開每一邊都跟站台要這個案件現有的內容。
    // 分頁：按哪一個就換到哪一個；這個案件還沒有需求時，需求那一頁不能打字。分頁右邊平常是空的，做不成時寫原因，換分頁就清掉。
    // 送出：打字框（message-field）送出字和檔案，站台回整段，畫好捲到最新的那一則在最上面（那一則比框矮就是捲到最下面）、清空打字框；
    // 連不上站台時字和檔案留在打字框，分頁右邊寫連不上
    // 放樣品、放 PLAN：放好了面板照這個案件新的樣子重畫（階段、最上面的動作會跟著變），停在同一個分頁
    // 對方新寫的、新放的：對話、樣品和上面只顯示的那幾格就地換；階段變了、有了需求，等打字框都是空的、沒有在確認時，整個面板重畫（按鈕會跟著變）
    const Talk = ({ row, form, again, renew }) => {
        form.querySelector('.sp-groups').after(document.getElementById('pmTalkSet').content.cloneNode(true));
        const say = form.querySelector('#pmSay');
        const Say = (words) => { say.textContent = words; };
        const tabs = [...form.querySelectorAll('[role="tab"]')];
        const Show = (picked) => tabs.forEach((tab) => {
            const on = tab === picked;
            const pane = form.querySelector('#' + tab.getAttribute('aria-controls'));
            tab.classList.toggle('active', on);
            tab.setAttribute('aria-selected', String(on));
            pane.classList.toggle('d-flex', on);
            pane.classList.toggle('d-none', !on);
            if (on) back.tab = tab.id;
        });
        back = back.id === row.id ? back : { id: row.id, tab: tabs[0].id, stage: row.stage, html: {} };
        // 剛給了客戶：換到「樣品」，網址在那裡
        if (back.stage === 'ready' && row.stage === 'sample') back.tab = 'pmTabSample';
        back.stage = row.stage;
        tabs.forEach((tab) => tab.addEventListener('click', () => { Show(tab); Say(''); }));
        Show(tabs.find((tab) => tab.id === back.tab));

        // 每一塊的內容：畫上去，也留一份給面板重畫時先放著
        const lists = { chat: form.querySelector('#pmChat'), sample: form.querySelector('#pmSample'), need: form.querySelector('#pmNeed') };
        const Draw = (key, html) => { lists[key].innerHTML = html; back.html[key] = html; };
        // 捲到最新的那一則在最上面（那一則比框矮就是捲到最下面）
        const Last = (list) => { list.scrollTop = [...list.querySelectorAll('article')].slice(-1).reduce((top, last) => top + last.getBoundingClientRect().top - list.getBoundingClientRect().top, list.scrollTop); };
        Object.entries(back.html).forEach(([key, html]) => { lists[key].innerHTML = html; });
        Last(lists.chat);
        Last(lists.need);

        // 放上去：成了就重畫面板，停在同一個分頁；連不上時寫在分頁右邊
        const Put = (box, url, values, files, words) => {
            box.busy = true;
            return Post(url, { id: row.id, ...values }, files).then((html) => {
                box.busy = false;
                if (html === undefined) { Say(say.dataset.lost); return; }
                again(words);
            });
        };

        // 一個聊天框：key 是中間那一塊，box 是打字框，url 是跟站台要的網址，name 是那句話在表單裡的名稱；Query 送一句話和檔案，都是空的就只要現有的
        const Wire = (key, box, url, name) => {
            const Query = (said, files) => Post(url, { id: row.id, [name]: said }, files).then((html) => {
                Say(html === undefined ? say.dataset.lost : '');
                if (html === undefined) return false;
                Draw(key, html);
                Last(lists[key]);
                return true;
            });
            box.addEventListener('send', async () => {
                box.busy = true;
                const done = await Query(box.value.trim(), box.files);
                box.busy = false;
                if (done) box.Clear();
                box.focus();
            });
            return Query;
        };

        // 樣品：送出網址或檔案就放上去；打了字的要是整個網址
        const link = form.querySelector('#pmSampleBox');
        link.addEventListener('input', () => Say(''));
        link.addEventListener('send', () => {
            const url = link.value.trim();
            if (url !== '' && !(/^https?:\/\/\S+$/i.test(url) && URL.canParse(url))) { Say(say.dataset.bad); return; }
            Put(link, root.dataset.sampleUrl, { url }, link.files, '已放上樣品');
        });
        const Samples = () => Post(root.dataset.sampleUrl, { id: row.id }, []).then((html) => { if (html === undefined) Say(say.dataset.lost); else Draw('sample', html); });
        Samples();
        // 客戶的網址：複製；停用、重新產生送到站台，做好只換這一塊
        lists.sample.addEventListener('click', async (event) => {
            const button = event.target.closest('[data-link]');
            if (!button) return;
            if (button.dataset.link === 'copy') {
                const url = form.querySelector('#pmLink');
                url.select();
                // 瀏覽器不給寫剪貼簿時，複製選起來的字；還是不行就說出來
                const done = await navigator.clipboard.writeText(url.value).then(() => true, () => document.execCommand('copy'));
                Say(done ? '' : '瀏覽器不給複製；網址已經選起來，請自己複製');
                if (done) { button.textContent = '已複製'; setTimeout(() => { button.textContent = '複製'; }, 2000); }
                return;
            }
            button.disabled = true;
            const answer = await fetch(root.dataset.actUrl, { method: 'POST', headers: { 'Content-Type': 'application/json', RequestVerificationToken: token }, body: JSON.stringify({ id: String(row.id), action: button.dataset.link }) })
                .then((got) => (got.ok && !got.redirected ? got.json() : Promise.reject(got))).catch(() => ({ kind: 'error', message: say.dataset.lost }));
            Say(answer.kind === 'success' ? '' : answer.message);
            await Samples();
        });
        // PLAN：不管原本的檔名，放上去的名稱是 PLAN.md
        const ask = form.querySelector('#pmNeedBox');
        const plan = form.querySelector('#pmPlanFile');
        form.querySelector('#pmPlan').addEventListener('click', () => plan.click());
        plan.addEventListener('change', () => [...plan.files].forEach((one) => Put(ask, root.dataset.chatUrl, { text: '放了 PLAN' }, [new File([one], 'PLAN.md', { type: 'text/markdown' })], '已放上 PLAN')));

        // 能不能問、輸入框裡的提示字由站台給（需求那一塊最下面那一行的 data-open、data-hint）；拿到之前不能問
        const Ready = () => {
            const { open, hint } = lists.need.querySelector('[data-open]')?.dataset ?? { open: 'false', hint: ask.getAttribute('placeholder') };
            ask.toggleAttribute('disabled', open !== 'true');
            ask.setAttribute('placeholder', hint);
            return open === 'true';
        };
        ask.setAttribute('disabled', '');
        const Need = Wire('need', ask, root.dataset.needUrl, 'ask');
        let ready = false;
        Need('', []).then(() => { ready = Ready(); });

        const text = form.querySelector('#pmChatBox');
        const Chat = Wire('chat', text, root.dataset.chatUrl, 'text');
        // 打開就算看過：有新訊息的，清單和功能選單的數字跟著換
        Chat('', []).then(() => { if (back.html.chat) Turns(back.html.chat); if (row.fresh > 0) renew(); });
        // 對一次：對話多了幾則就換上（本來就看著最下面的，捲到最新的那一則），上面的字和樣品也換；late 是面板還沒跟上
        let late = false;
        let stage = row.stage;
        const me = {
            row,
            Look: async (html, got) => {
                // 需求還在整理：再要一次，整理好就能問
                if (row.plan && !ready) ready = await Need('', []).then(Ready);
                const chat = lists.chat;
                if (got.count > chat.querySelectorAll('article').length) {
                    const low = chat.scrollHeight - chat.scrollTop - chat.clientHeight < 8;
                    Draw('chat', html);
                    if (low) Last(chat);
                    late = true;
                }
                if (!late && got.stage === stage) return;
                late = true;
                const now = await renew();
                await Samples();
                if (!now || live !== me) return;
                stage = now.stage;
                if (now.stage === row.stage && now.plan === row.plan) { late = false; return; }
                if ([text, link, ask].some((one) => !one.empty || one.busy) || form.querySelector('.sp-form-ask:not(.d-none)')) return;
                const at = document.activeElement.id;
                await again('');
                if (at) (document.getElementById(at) || panel).focus({ preventScroll: true });
            }
        };
        live = me;
    };

    window.StandardPage.Start({
        root: document.getElementById('page'),
        panel: document.getElementById('panel'),
        token,
        kind: 'pm',
        urls: { list: root.dataset.listUrl, log: root.dataset.logUrl, act: root.dataset.actUrl },
        one: '案件', empty: '還沒有案件', name: 'subject', no: 'no', add: false, edit: false,
        watch: true,
        fields: [
            { key: 'no', name: '單號', group: '案件', fixed: true, mono: true, pri: 2 },
            { key: 'customer', name: '客戶', group: '案件', fixed: true },
            { key: 'subject', name: '項目', group: '案件', fixed: true, pri: 3 },
            { key: 'stage_text', name: '階段', group: '案件', kind: 'pick', value: 'stage', fixed: true, items: () => stages },
            { key: 'fresh', name: '新訊息', kind: 'count', unit: '則', form: false, mark: (row) => (row.fresh > 0 ? 'solid' : '') },
            { key: 'progress_text', name: '開發進度', group: '案件', fixed: true, pri: 4 },
            { key: 'last_text', name: '最後往來', group: '跟客戶的往來', fixed: true, pri: 5 },
            { key: 'contact', name: '聯絡人', group: '案件', list: false, fixed: true },
            { key: 'source', name: '來源', group: '案件', list: false, fixed: true },
            { key: 'sample_text', name: '樣品', group: '文件', list: false, fixed: true },
            { key: 'look_text', name: '客戶看樣品', group: '文件', list: false, fixed: true },
            { key: 'agree_text', name: '客戶確認', group: '文件', list: false, fixed: true },
            { key: 'quote_text', name: '報價單', group: '文件', list: false, fixed: true },
            { key: 'apply_text', name: '申請表單', group: '文件', list: false, fixed: true },
            { key: 'contract_text', name: '合約', group: '文件', list: false, fixed: true },
            { key: 'dev_name', name: '開發人員', group: '案件', list: false, fixed: true },
            { key: 'talk_text', name: '跟客戶的往來', group: '跟客戶的往來', list: false, fixed: true, wide: true, lines: true }
        ],
        acts: (row) => acts[row.stage] || [],
        wire: Talk
    });
})();
