'use strict';

// 案件的畫面：PM、開發看案件清單，在面板裡跟開發對話、放樣品、問需求
(function () {
    const root = document.getElementById('pm');
    // 每一個動作的按鈕：一個案件現在有哪幾個動作由資料庫給
    const acts = {
        back: { key: 'back', name: '退回上一階段', icon: 'left', type: 'undo', look: 'btn-outline-secondary' },
        sample: { key: 'sample', name: '給客戶', icon: 'send', type: 'sure', look: 'btn-primary', stay: true, warn: '客戶用網址就看得到這一版，網址在「樣品」分頁' },
        agree: { key: 'agree', name: '客戶已確認', icon: 'check', type: 'sure', look: 'btn-outline-secondary', stay: true, warn: '客戶在電話、LINE 說可以了才按' },
        quote: { key: 'quote', name: '報價已給客戶', icon: 'check', type: 'sure', look: 'btn-primary', stay: true, warn: '客戶用「樣品」分頁的網址就看得到這一張，給了之後不能改' },
        chase: { key: 'chase', name: '追進度', icon: 'send', type: 'go', look: 'btn-primary', stay: true },
        cancel: { key: 'cancel', name: '取消這張單', icon: 'ban', type: 'undo' }
    };

    const token = root.querySelector('input[name="__RequestVerificationToken"]').value;
    const urls = JSON.parse(root.dataset.actUrls);

    // 送到站台：把一句話和選的檔送出，拿回畫好的內容
    const Post = (url, values, files) => {
        const sent = new FormData();
        Object.entries({ __RequestVerificationToken: token, ...values }).forEach(([key, value]) => sent.append(key, value));
        files.forEach((file) => sent.append('file', file));
        return window.Ask(url, { method: 'POST', body: sent })
            .then((back) => (back ? back.text() : undefined))
            .catch(() => undefined);
    };
    // 送一件事：把一個動作送到站台，拿回成不成和原因
    const Send = (url, values, files) => Post(url, values, files).then((text) => (text === undefined ? undefined : JSON.parse(text)));

    let back = { id: 0, tab: '', stage: '', html: {} };
    let live = null;
    const panel = document.getElementById('panel');
    panel.addEventListener('hide.bs.offcanvas', () => { back = { id: 0, tab: '', stage: '', html: {} }; live = null; });

    // 換上對話：讀站台回的對話有幾則、走到哪一步，功能選單「案件」右邊的數字跟著換
    const Turns = (html) => {
        const part = document.createElement('template');
        part.innerHTML = html;
        const { fresh, stage } = part.content.querySelector('[data-fresh]').dataset;
        document.querySelectorAll('[data-count="Pm"]').forEach((one) => { one.textContent = fresh; });
        return { count: part.content.querySelectorAll('article').length, stage };
    };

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

    // 案件的分頁：面板裡對話、樣品、需求、報價四個分頁，一打開就拿這個案件現有的內容
    const Talk = ({ row, form, again, renew }) => {
        form.querySelector('.sp-groups').after(document.getElementById('pmTalkSet').content.cloneNode(true));
        const say = form.querySelector('#pmSay');
        // 寫原因：在分頁右邊寫做不成的原因或連不上
        const Say = (words) => { say.textContent = words; };
        const tabs = [...form.querySelectorAll('[role="tab"]')];
        // 換分頁：顯示選到的分頁，記住下次打開停在這一頁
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
        if (back.stage === 'ready' && row.stage === 'sample') back.tab = 'pmTabSample';
        if (back.stage === 'sample' && row.stage === 'agreed' && form.querySelector('#pmTabQuote')) back.tab = 'pmTabQuote';
        back.stage = row.stage;
        tabs.forEach((tab) => tab.addEventListener('click', () => { Show(tab); Say(''); }));
        Show(tabs.find((tab) => tab.id === back.tab));

        const lists = { chat: form.querySelector('#pmChat'), sample: form.querySelector('#pmSample'), need: form.querySelector('#pmNeed'), quote: form.querySelector('#pmQuote') };
        // 換上內容：把站台回的一段畫進分頁，也記下來給下次打開用
        const Draw = (key, html) => { lists[key].innerHTML = html; back.html[key] = html; };
        // 捲到最新：讓最新的那一則出現在框的最上面
        const Last = (list) => { list.scrollTop = [...list.querySelectorAll('article')].slice(-1).reduce((top, last) => top + last.getBoundingClientRect().top - list.getBoundingClientRect().top, list.scrollTop); };
        Object.entries(back.html).forEach(([key, html]) => { lists[key].innerHTML = html; });
        Last(lists.chat);
        Last(lists.need);

        // 放上去：送出一句話或檔，成了就重畫面板、停在同一個分頁，不成就在分頁右邊寫原因
        const Put = (box, url, values, files, words) => {
            box.busy = true;
            return Send(url, { id: row.id, ...values }, files).then((answer) => {
                box.busy = false;
                if (answer?.kind !== 'success') { Say(answer ? answer.message : window.Lost()); return; }
                again(words);
            });
        };

        // 聊天框：讓一個分頁讀現有的內容、送出一句話
        const Wire = (key, box, url, write) => {
            // 拿現有的：跟站台拿這個分頁現在的內容
            const Query = () => Post(url, { id: row.id }, []).then((html) => {
                Say(html === undefined ? window.Lost() : '');
                if (html === undefined) return false;
                Draw(key, html);
                Last(lists[key]);
                return true;
            });
            box.addEventListener('send', async () => {
                box.busy = true;
                const answer = await Send(write, { id: row.id, body: box.value.trim() }, box.files);
                if (answer?.kind !== 'success') Say(answer ? answer.message : window.Lost());
                const done = answer?.kind === 'success' && await Query();
                box.busy = false;
                if (done) box.Clear();
                box.focus();
            });
            return Query;
        };

        // 按一顆按鈕：把一組值送到站台，拿回成不成和原因
        const Press = (url, values) => window.Ask(url, { method: 'POST', headers: { 'Content-Type': 'application/json', RequestVerificationToken: token }, body: JSON.stringify(values) })
            .then((got) => got.json()).catch(() => ({ kind: 'error', message: window.Lost() }));

        const link = form.querySelector('#pmSampleBox');
        link.addEventListener('input', () => Say(''));
        link.addEventListener('send', () => {
            Put(link, root.dataset.putUrl, { body: link.value.trim() }, link.files, '已放上樣品');
        });
        // 拿樣品：跟站台拿這個案件的樣品，畫進樣品分頁
        const Samples = () => Post(root.dataset.sampleUrl, { id: row.id }, []).then((html) => { if (html === undefined) Say(window.Lost()); else Draw('sample', html); });
        Samples();
        lists.sample.addEventListener('click', async (event) => {
            const button = event.target.closest('[data-link]');
            if (!button) return;
            if (button.dataset.link === 'copy') {
                const url = form.querySelector('#pmLink');
                url.select();
                const done = await Promise.resolve().then(() => navigator.clipboard.writeText(url.value)).then(() => true, () => document.execCommand('copy'));
                Say(done ? '' : '瀏覽器不給複製；網址已經選起來，請自己複製');
                if (done) { button.textContent = '已複製'; setTimeout(() => { button.textContent = '複製'; }, 2000); }
                return;
            }
            button.disabled = true;
            const answer = await Press(urls[button.dataset.link], { kind: 'pm', id: String(row.id) });
            Say(answer.kind === 'success' ? '' : answer.message);
            await Samples();
        });
        // 拿報價：跟站台拿這個案件的每一張報價單，畫進報價分頁
        const Quotes = () => (quote ? Post(root.dataset.quoteUrl, { id: row.id }, []).then((html) => { if (html === undefined) Say(window.Lost()); else { quote.Draw(html); back.html.quote = html; } }) : Promise.resolve());
        const quote = lists.quote && window.PmQuote({
            pane: lists.quote,
            id: row.id,
            load: Quotes,
            send: (what, values) => Press(root.dataset[what + 'Url'], values),
            done: again,
            hold: (on) => form.querySelectorAll('[data-does="quote"]').forEach((one) => { one.disabled = on; one.title = on ? '報價單還在改，先儲存或取消' : ''; })
        });
        Quotes();

        const ask = form.querySelector('#pmNeedBox');
        const plan = form.querySelector('#pmPlanFile');
        form.querySelector('#pmPlan').addEventListener('click', () => plan.click());
        plan.addEventListener('change', () => [...plan.files].forEach((one) => Put(ask, root.dataset.talkUrl, { body: '放了 PLAN' }, [new File([one], 'PLAN.md', { type: 'text/markdown' })], '已放上 PLAN')));

        // 能不能問：照站台給的決定需求那一塊能不能問、提示字寫什麼
        const Ready = () => {
            const { open, hint } = lists.need.querySelector('[data-open]')?.dataset ?? { open: 'false', hint: ask.getAttribute('placeholder') };
            ask.toggleAttribute('disabled', open !== 'true');
            ask.setAttribute('placeholder', hint);
            return open === 'true';
        };
        ask.setAttribute('disabled', '');
        const Need = Wire('need', ask, root.dataset.needUrl, root.dataset.askUrl);
        let ready = false;
        Need().then(() => { ready = Ready(); });

        const text = form.querySelector('#pmChatBox');
        const Chat = Wire('chat', text, root.dataset.chatUrl, root.dataset.talkUrl);
        Chat().then(() => { if (back.html.chat) Turns(back.html.chat); if (row.fresh > 0) renew(); });
        let late = false;
        let stage = row.stage;
        const me = {
            row,
            Look: async (html, got) => {
                if (row.plan && !ready) ready = await Need().then(Ready);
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
                if (quote && !quote.open) await Quotes();
                if (!now || live !== me) return;
                stage = now.stage;
                if (now.stage === row.stage && now.plan === row.plan) { late = false; return; }
                if (quote?.open || [text, link, ask].some((one) => !one.empty || one.busy) || form.querySelector('.sp-form-ask:not(.d-none)')) return;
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
        urls: { options: root.dataset.optionsUrl, list: root.dataset.listUrl, log: root.dataset.logUrl, act: urls },
        one: '案件', empty: '還沒有案件', name: 'subject', no: 'no', add: false, edit: false,
        watch: true,
        fields: [
            { key: 'no', name: '單號', group: '案件', fixed: true, mono: true, pri: 2 },
            { key: 'customer', name: '客戶', group: '案件', fixed: true },
            { key: 'subject', name: '項目', group: '案件', fixed: true, pri: 3 },
            { key: 'stage_text', name: '階段', group: '案件', kind: 'pick', value: 'stage', fixed: true, items: (options) => (options.stages || []).map((one) => ({ value: one.stage, label: one.stage_text, hint: '' })) },
            { key: 'fresh', name: '新訊息', kind: 'count', unit: '則', form: false, mark: (row) => (row.fresh > 0 ? 'solid' : '') },
            { key: 'progress_text', name: '開發進度', group: '案件', fixed: true, pri: 4 },
            { key: 'last_text', name: '最後往來', group: '客戶往來紀錄', fixed: true, pri: 5 },
            { key: 'contact', name: '聯絡人', group: '案件', list: false, fixed: true },
            { key: 'source', name: '來源', group: '案件', list: false, fixed: true },
            { key: 'sample_text', name: '樣品', group: '文件', list: false, fixed: true },
            { key: 'look_text', name: '樣品查看紀錄', group: '文件', list: false, fixed: true },
            { key: 'agree_text', name: '客戶確認', group: '文件', list: false, fixed: true },
            { key: 'quote_text', name: '報價單', group: '文件', list: false, fixed: true },
            { key: 'apply_text', name: '申請表單', group: '文件', list: false, fixed: true },
            { key: 'contract_text', name: '合約', group: '文件', list: false, fixed: true },
            { key: 'dev_name', name: '開發人員', group: '案件', list: false, fixed: true },
            { key: 'talk_text', name: '客戶往來紀錄', group: '客戶往來紀錄', list: false, fixed: true, wide: true, lines: true }
        ],
        acts: (row) => (row.acts || []).filter((key) => acts[key]).map((key) => acts[key]),
        wire: Talk
    });
})();
