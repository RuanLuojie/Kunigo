'use strict';

(function () {
    const One = (selector, root) => root.querySelector(selector);
    const All = (selector, root) => [...root.querySelectorAll(selector)];

    const pane = document.getElementById('cp-style');
    const busy = '正在處理這張圖';
    const why = { kind: '要放圖檔（PNG、JPG、WebP、SVG）', big: '圖檔最大 10 MB' };
    let turn = 0;
    let wait = 0;

    // 一格的值跟預設比：按「改回預設」換掉的就是這幾個
    const Kept = (row) => All('[data-original]', row).filter((one) => !one.matches('.clf-text'));
    const Value = (one) => (one.type === 'checkbox' ? String(one.checked) : one.value);
    const Same = (row) => Kept(row).every((one) => Value(one) === one.dataset.original) && All('[name="wall_type"][value="color"]', row).every((one) => !one.checked);

    // 每一格的「改回預設」：現在就是預設的不能按；背景選圖時顏色不能改，選純色時不能選圖
    function Marks() {
        All('[data-back]', pane).forEach((one) => { one.disabled = Same(one.closest('[data-name]')); });
        const colored = One('[name="wall_type"][value="color"]', pane).checked;
        One('.st-color', pane).disabled = !colored;
        One('[data-put="wall"]', pane).parentElement.querySelector('[data-pick]').disabled = colored;
    }

    // 換預覽：照畫面上現在的值重畫，連改好幾次只畫最後那一次
    function Preview() {
        clearTimeout(wait);
        wait = setTimeout(async () => {
            const form = One('form', pane);
            turn += 1;
            const mine = turn;
            const html = await window.Ask(form.dataset.preview, { method: 'POST', body: new FormData(form) }).then((back) => back && back.text()).catch(() => null);
            if (mine === turn && html !== null && form.isConnected) One('#stylePreview', pane).innerHTML = html;
        }, 120);
    }

    // 那一格下面的一句話：平常寫說明，出錯時寫原因
    function Says(row, text, look) {
        const line = One('[data-says]', row);
        line.textContent = text || line.dataset.says;
        line.classList.toggle('sp-warn', look === 'warn');
    }

    // 告訴控制台這一格改過了
    const Tell = (input) => input.dispatchEvent(new Event('change', { bubbles: true }));

    // 放一張圖：讀好、做好各種大小，送給站台，這一格換成它
    async function Put(pick) {
        const row = pick.closest('[data-name]');
        const form = One('form', pane);
        const input = One('input[type="text"][hidden]', row);
        const file = pick.files[0];
        pick.value = '';
        const slow = setTimeout(() => Says(row, busy), 300);
        const got = await window.ReadSitePicture(file, pick.dataset.put);
        let answer = { kind: 'error', message: why[got.why] };
        if (!got.why) {
            const sent = new FormData();
            sent.append('__RequestVerificationToken', One('input[name="__RequestVerificationToken"]', form).value);
            Object.entries(got.about).forEach(([key, value]) => sent.append(key, value));
            got.files.forEach((one) => sent.append('file', one.blob, one.name));
            answer = await window.Ask(form.dataset.picture, { method: 'POST', body: sent }).then((back) => back && back.json()).catch(() => null) || { kind: 'error', message: window.Lost() };
        }
        clearTimeout(slow);
        if (!input.isConnected) return;
        Says(row, answer.kind === 'success' ? '' : answer.message, answer.kind === 'success' ? '' : 'warn');
        if (answer.kind !== 'success') return;
        input.value = answer.id;
        Tell(input);
    }

    // 改回預設：這一格換成 Kunigo 原本的，按「儲存」才生效
    function Back(row) {
        Kept(row).forEach((one) => {
            if (one.type === 'checkbox') one.checked = one.dataset.original === 'true';
            else one.value = one.dataset.original;
        });
        All('[name="wall_type"][value="picture"]', row).forEach((one) => { one.checked = true; });
        if (One('[data-says]', row)) Says(row);
        Tell(Kept(row)[0]);
        One('input:not([hidden]):not(:disabled), textarea, [data-pick]', row).focus();
    }

    pane.addEventListener('click', (event) => {
        const pick = event.target.closest('[data-pick]');
        const back = event.target.closest('[data-back]');
        if (pick) One('[data-put]', pick.parentElement).click();
        if (back) Back(back.closest('[data-name]'));
    });

    pane.addEventListener('change', (event) => {
        if (event.target.matches('[data-put]') && event.target.files.length > 0) Put(event.target);
    });
    ['input', 'change'].forEach((name) => pane.addEventListener(name, (event) => {
        if (event.target.matches('[data-put]')) return;
        Marks();
        Preview();
    }));

    // 表單重新要來時，每一格的「改回預設」照新的值
    new MutationObserver(() => { if (One('form', pane)) Marks(); }).observe(pane, { childList: true });
})();
