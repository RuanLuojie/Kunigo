'use strict';

(function () {
    const body = document.getElementById('cpBody');
    const by = (id) => document.getElementById(id);
    let looking = 0;

    // 種類欄位：寄件服務的種類選到哪個，另一種的欄位就停用
    body.addEventListener('change', (event) => {
        if (!event.target.matches('.cp-kind')) return;
        event.target.closest('.cp-item').querySelectorAll('fieldset[data-kind]').forEach((one) => { one.disabled = one.dataset.kind !== event.target.value; });
    });

    // 用現有的 IP 清單：原本的內容會換掉，打出名稱才送
    body.addEventListener('click', (event) => {
        const hit = event.target.closest('[data-pick]');
        if (!hit) return;
        const name = hit.dataset.pick;
        window.askConfirm({
            action: '用這一份 IP 清單', verb: '換掉', kind: ' IP 清單', target: name, note: ' 原本的內容，找不回來。', more: '裡面的 IP 和網段會全部換成 Kunigo 的黑名單，在 Cloudflare 用到這份清單的規則也會跟著變',
            word: name, act: '用這一份', run: () => window.ControlPage.Send(hit.dataset.to, { list_name: name })
        });
    });

    // 條件下面那一行：條件寫錯時換成哪裡不對，寫對了換回範例
    function Say(fault) {
        const line = by('ruleSays');
        line.classList.toggle('rule-bad', fault !== '');
        line.lastElementChild.className = fault ? 'sp-warn text-break' : 'sp-cap';
        line.lastElementChild.textContent = fault || line.dataset.none;
        by('ruleCondition').setAttribute('aria-invalid', String(fault !== ''));
        by('ruleCondition').classList.toggle('is-invalid', fault !== '');
    }

    // 存之前先看：規則改了，下面換成照現在填的會碰到誰；連改兩次只放後面那一次的
    async function Look(form) {
        const mine = looking += 1;
        const back = await window.Ask(form.dataset.look, { method: 'POST', body: new FormData(form) });
        const text = back ? await back.text().catch(() => null) : null;
        if (looking !== mine || !form.isConnected) return;
        if (text === null || back.headers.get('content-type').includes('json')) {
            Say(text === null ? window.Lost() : JSON.parse(text).message);
            return;
        }
        Say('');
        by('rulePreview').innerHTML = text;
        window.lucide.createIcons();
    }

    // 規則的欄位變了：勾了寄送通知信才有「通知信範本」，停下來半秒就重新看預計封鎖對象
    function Touched(event) {
        const form = event.target.closest('#FormDataRule');
        if (!form || event.target.closest('[data-put]')) return;
        by('ruleLetterRow').hidden = by('ruleLetterRow').disabled = !by('ruleMails').checked;
        looking += 1;
        const mine = looking;
        if (by('ruleCondition').value.trim() === '') Say('');
        else setTimeout(() => { if (looking === mine) Look(form); }, 500);
    }
    body.addEventListener('input', Touched);
    body.addEventListener('change', Touched);

    // 條件那一格有沒有停過游標：停過的放進它停的位置，沒停過的接在最後面
    body.addEventListener('focusout', (event) => {
        if (event.target.id === 'ruleCondition') event.target.dataset.met = 'true';
    });

    // 放進條件：選一個資料欄位、一個站台功能，寫進游標的位置，那一格清空等下一次選
    body.addEventListener('change', (event) => {
        const pick = event.target.closest('[data-put]');
        if (!pick || pick.value === '') return;
        const box = by('ruleCondition');
        const [from, to] = box.dataset.met ? [box.selectionStart, box.selectionEnd] : [box.value.length, box.value.length];
        const gap = from > 0 && !/[\s(]/.test(box.value[from - 1]) ? ' ' : '';
        const text = gap + pick.dataset.put.replace('{}', () => pick.value);
        queueMicrotask(() => {
            pick.value = '';
            box.setRangeText(text, from, to, 'end');
            box.focus();
            box.dispatchEvent(new Event('input', { bubbles: true }));
        });
    });

    // 刪除規則：按了換成確認，再按一次才刪；去按別的就收回
    body.addEventListener('click', (event) => {
        const hit = event.target.closest('#ruleDelete');
        const drop = by('ruleDelete');
        if (!drop) return;
        const sure = hit !== null && drop.dataset.sure !== 'true';
        if (hit && !sure) window.ControlPage.Send(hit.dataset.to);
        drop.dataset.sure = String(sure);
        drop.lastElementChild.textContent = sure ? '確定刪除' : '刪除';
        by('ruleSure').textContent = sure ? by('ruleSure').dataset.text : '';
    });

    // 從外部服務回來：網址上帶著對方給的碼，從網址收掉，交給站台換成連接
    const back = new URLSearchParams(window.location.search);
    if (back.has('state')) {
        window.history.replaceState(null, '', window.location.pathname + window.location.hash);
        window.ControlPage.Send(document.getElementById('cpKey').action, Object.fromEntries(back));
    }
})();
