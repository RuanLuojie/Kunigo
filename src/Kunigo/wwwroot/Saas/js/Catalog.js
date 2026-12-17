'use strict';

// 目錄管理（Areas/Saas/Views/Catalog/Index.cshtml）：目錄樹的選取、搜尋、新增、拖曳，設定改了一格就存，換圖示。
// 目錄樹和設定的樣子由站台的部分視圖畫，這裡只在做完一件事後跟站台要新的一份換上去。
(function () {
    const root = document.getElementById('catalog');
    const tree = document.getElementById('catTree');
    const panel = document.getElementById('catItem');
    const find = document.getElementById('catFind');
    const token = root.querySelector('input[name="__RequestVerificationToken"]').value;
    const text = root.querySelector('[data-status-role="text"]');
    const rows = () => [...tree.querySelectorAll('.cat-row')];
    const form = () => panel.querySelector('#FormDataItem');
    let picked = '';
    let dragged = null;
    let swapping = false;

    // ── 跟站台說話 ────────────────────
    // 最下面那一行寫一句話；做不成的是紅字
    const says = (message, bad) => {
        window.showStatus(message);
        text.classList.toggle('text-danger', !!bad);
    };

    // 拿一塊畫面：連不上、登入過期是 null
    const take = (url) => fetch(url).then((got) => (got.ok && !got.redirected ? got.text() : null)).catch(() => null);

    // 一次做一件，照按的順序送；做成了換上新的畫面，停在那一項（拖曳的停在原本選的）
    let line = Promise.resolve();
    const send = (url, body, then, back) => {
        line = line.then(() => fetch(url, {
            method: 'POST',
            headers: { RequestVerificationToken: token, 'Content-Type': 'application/json' },
            body: JSON.stringify(body)
        }).then((got) => (got.ok && !got.redirected ? got.json() : null)).catch(() => null)).then(async (answer) => {
            const done = answer && answer.kind === 'success';
            if (done && !await show(body.action === 'drop' ? picked : answer.id)) { return; }
            if (done && body.action !== 'drop') { reveal(); }
            says(answer ? answer.message : root.dataset.lost, !done);
            if (done && then) { then(); }
            if (!done && back) { back(); }
        });
    };
    const act = (action, id, more, then) => send(root.dataset.actUrl, Object.assign({ action, id: Number(id || 0) }, more), then);

    // ── 換上新的畫面 ────────────────────
    // 目錄樹、設定一起換；正在打字的那一格，打到一半的字和游標帶過去
    const show = async (id) => {
        const [left, right] = await Promise.all([take(root.dataset.treeUrl), take(root.dataset.itemUrl + (id ? '?at=' + id : ''))]);
        if (left === null || right === null) { says(root.dataset.lost, true); return false; }

        const held = panel.contains(document.activeElement) && document.activeElement.id ? document.activeElement : null;
        const same = held && form() && form().dataset.id === String(id || '');
        swapping = true;
        tree.innerHTML = left;
        panel.innerHTML = right;
        swapping = false;

        document.getElementById('catCount').textContent = tree.firstElementChild.dataset.count;
        // 換了一項：設定從頭看起（手機上設定在目錄樹的上面，外面那一層一起捲回最上面）
        const before = picked;
        picked = form() ? form().dataset.id : '';
        if (picked !== before) { [panel, panel.parentElement].forEach((box) => { box.scrollTop = 0; }); }
        rows().forEach((row) => row.classList.toggle('active', row.dataset.id === picked));
        filter();
        icons();
        window.lucide.createIcons();

        const next = same ? document.getElementById(held.id) : null;
        if (next && !next.disabled) {
            if (next.type === 'text') { next.value = held.value; }
            next.focus();
            if (next.type === 'text') { next.setSelectionRange(held.selectionStart, held.selectionEnd); }
        }
        return true;
    };

    // ── 目錄樹 ────────────────────
    // 選到的那一列在目錄樹那一欄看不到時，把那一欄捲到剛好看得到
    const reveal = () => rows().filter((row) => row.dataset.id === picked).forEach((row) => {
        const box = tree.parentElement.getBoundingClientRect();
        const at = row.getBoundingClientRect();
        tree.parentElement.scrollTop += Math.min(0, at.top - box.top - 8) + Math.max(0, at.bottom - box.bottom + 8);
    });

    // 搜尋：名稱有那個字的留著，它上面的目錄一起留；目錄有那個字，底下全部留
    const filter = () => {
        const word = find.value.trim().toLowerCase();
        const all = rows();
        const depth = (row) => Number(row.dataset.depth);
        const keep = new Set();
        const above = [];
        all.forEach((row) => {
            above.length = depth(row);
            const hit = row.dataset.name.toLowerCase().includes(word);
            if (hit) { above.filter((one) => one).forEach((one) => keep.add(one.row)); }
            if (hit || above.some((one) => one && one.hit)) { keep.add(row); }
            above.push({ row, hit: hit && row.dataset.type !== 'page' });
        });
        all.forEach((row) => row.classList.toggle('d-none', !keep.has(row)));
        all.forEach((row) => row.classList.toggle('d-flex', keep.has(row)));
        const none = document.getElementById('catNone');
        none.textContent = '找不到「' + find.value.trim() + '」';
        none.hidden = keep.size > 0 || all.length === 0;
    };
    // 搜尋清掉時，捲回選到的那一項
    find.addEventListener('input', () => { filter(); if (find.value === '') { reveal(); } });

    // 原地新增：在新的那一項會出現的位置多一列輸入框；Enter 加進去，Esc、沒打字按 Enter 取消
    const create = (folder) => {
        tree.querySelectorAll('.cat-new').forEach((old) => old.remove());
        find.value = '';
        filter();

        const box = document.getElementById('catNew').content.firstElementChild.cloneNode(true);
        const input = box.querySelector('input');
        const name = folder ? '畫面名稱' : '目錄名稱';
        input.placeholder = name;
        input.setAttribute('aria-label', name);
        box.style.setProperty('--depth', folder ? Number(folder.dataset.depth) + 1 : 0);

        // 目錄底下最後一列的後面；新增目錄是整棵樹的最後
        const list = rows();
        const after = folder ? list.slice(list.indexOf(folder) + 1) : [];
        const end = after.findIndex((row) => Number(row.dataset.depth) <= Number(folder.dataset.depth));
        const last = folder ? [folder, ...(end < 0 ? after : after.slice(0, end))].pop() : list[list.length - 1];
        if (last) { last.after(box); } else { tree.firstElementChild.append(box); }

        input.addEventListener('keydown', (event) => {
            if (event.isComposing) { return; }
            if (event.key === 'Escape' || (event.key === 'Enter' && input.value.trim() === '')) { box.remove(); }
            if (event.key === 'Enter' && input.value.trim() !== '') {
                act(folder ? 'add-page' : 'add-folder', folder && folder.dataset.id, { name: input.value.trim() });
            }
        });
        box.scrollIntoView({ block: 'nearest' });
        input.focus();
    };
    document.getElementById('catAdd').addEventListener('click', () => create(null));

    tree.addEventListener('click', (event) => {
        const row = event.target.closest('.cat-row');
        if (!row) { return; }
        if (event.target.closest('[data-add]')) { create(row); return; }
        line = line.then(() => show(row.dataset.id)).then((shown) => shown && says(root.dataset.plain));
    });

    // 拖曳：畫面放到畫面或目錄上，目錄放到同一層的目錄上；放得進去的那一列才加虛線
    const fits = (row) => row && dragged && row !== dragged && (dragged.dataset.type === 'page' || row.dataset.type === dragged.dataset.type);
    const mark = (row) => rows().forEach((one) => { one.dataset.drop = one === row ? 'yes' : 'no'; });
    tree.addEventListener('dragstart', (event) => {
        dragged = event.target.closest('.cat-row');
        event.dataTransfer.effectAllowed = 'move';
        event.dataTransfer.setData('text/plain', dragged.dataset.name);
    });
    tree.addEventListener('dragover', (event) => {
        const row = event.target.closest('.cat-row');
        mark(fits(row) ? row : null);
        if (fits(row)) { event.preventDefault(); }
    });
    tree.addEventListener('dragleave', (event) => { if (!tree.contains(event.relatedTarget)) { mark(null); } });
    tree.addEventListener('dragend', () => { mark(null); dragged = null; });
    tree.addEventListener('drop', (event) => {
        const row = event.target.closest('.cat-row');
        event.preventDefault();
        if (fits(row)) { act('drop', dragged.dataset.id, { target: Number(row.dataset.id) }); }
    });

    // ── 設定 ────────────────────
    // 改了一格就存：只送改的那一格；同一個值不送第二次
    const save = (field, value, back) => send(root.dataset.saveUrl, { id: Number(form().dataset.id), [field]: value }, null, back);
    const leave = (input) => {
        if (swapping || !input.name || input.type !== 'text' || input.value === (input.dataset.sent ?? input.defaultValue)) { return; }
        input.dataset.sent = input.value;
        save(input.name, input.value);
    };
    panel.addEventListener('submit', (event) => event.preventDefault());
    panel.addEventListener('focusout', (event) => leave(event.target));
    panel.addEventListener('keydown', (event) => {
        if (event.key !== 'Enter' || event.isComposing || event.target.type !== 'text') { return; }
        event.preventDefault();
        leave(event.target);
    });
    panel.addEventListener('change', (event) => {
        // 存不成：開關、下拉選單回到原本的值；打的字留著讓人改
        const input = event.target;
        if (input.name === 'parent') { save('parent', input.value, () => [...input.options].forEach((one) => { one.selected = one.defaultSelected; })); }
        if (input.name === 'shown') { save('shown', input.checked, () => { input.checked = input.defaultChecked; }); }
    });

    panel.addEventListener('click', (event) => {
        const on = (key) => event.target.closest('[data-' + key + ']');
        const name = form() && form().dataset.name;

        if (on('act')) { act(on('act').dataset.act, picked); }
        if (on('remove')) {
            const kind = on('remove').dataset.remove;
            window.askConfirm({
                action: '移除' + kind, verb: '移除', kind, target: name, note: '，找不回來。', more: on('remove').dataset.more,
                word: name, act: '移除這個' + kind, run: () => act('remove', picked, { name })
            });
        }
    });

    // ── 換圖示 ────────────────────
    // 站台那一份 Lucide 的每一個圖示：同一個圖示有好幾個名稱時只列一個，其他名稱當關鍵字
    const kebab = (name) => name.replace(/([a-z0-9])([A-Z])/g, '$1-$2').replace(/([A-Z])(?=[A-Z][a-z])/g, '$1-').replace(/([A-Za-z])([0-9])/g, '$1-$2').toLowerCase();
    const glyphs = (() => {
        const all = new Map();
        Object.entries(window.lucide.icons).forEach(([name, nodes]) => all.set(nodes, [...(all.get(nodes) || []), kebab(name)]));
        return [...all].map(([nodes, names]) => ({ nodes, name: names[names.length - 1], words: names })).sort((a, b) => (a.name < b.name ? -1 : 1));
    })();
    const icons = () => {
        const box = panel.querySelector('#catIcon');
        if (!box) { return; }
        const search = box.querySelector('#catIconFind');
        const list = box.querySelector('[data-icons="list"]');

        // 名稱有那個字的排前面，再來是關鍵字有那個字的，全部列出
        const draw = () => {
            const word = search.value.trim().toLowerCase();
            const byName = glyphs.filter((one) => one.name.includes(word));
            const byWord = glyphs.filter((one) => !one.name.includes(word) && one.words.some((other) => other.includes(word)));
            const found = [...byName, ...byWord];
            box.querySelector('[data-icons="count"]').textContent = found.length;
            list.replaceChildren(...found.map((one) => {
                const button = document.createElement('button');
                const name = document.createElement('span');
                button.type = 'button';
                button.className = 'cat-glyph btn btn-outline-secondary border-0 w-100 gap-1 py-2 overflow-hidden';
                button.classList.toggle('active', one.words.includes(box.dataset.icon));
                button.title = one.name;
                button.dataset.glyph = one.name;
                name.className = 'fs-desc text-body-secondary text-truncate w-100';
                name.textContent = one.name;
                button.append(window.lucide.createElement(one.nodes), name);
                return button;
            }));
            if (found.length === 0) {
                const none = document.createElement('span');
                none.className = 'cat-none text-body-secondary';
                none.textContent = '找不到「' + search.value.trim() + '」，Lucide 的名稱與關鍵字都是英文。';
                list.append(none);
            }
        };
        const menu = () => bootstrap.Dropdown.getOrCreateInstance(box.querySelector('[data-bs-toggle="dropdown"]'));

        box.addEventListener('show.bs.dropdown', () => { search.value = ''; draw(); });
        box.addEventListener('shown.bs.dropdown', () => {
            list.querySelectorAll('.active').forEach((one) => { list.scrollTop += one.getBoundingClientRect().top - list.getBoundingClientRect().top; });
            search.focus();
        });
        search.addEventListener('input', draw);
        box.querySelector('[data-icons="close"]').addEventListener('click', () => menu().hide());
        list.addEventListener('click', (event) => {
            const button = event.target.closest('[data-glyph]');
            if (button) { menu().hide(); save('icon', button.dataset.glyph); }
        });
    };

    show('');
})();
