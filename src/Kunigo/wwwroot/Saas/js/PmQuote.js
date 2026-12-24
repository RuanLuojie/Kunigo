'use strict';

// 報價分頁：PM 在案件面板看每一張報價單，開、改、刪還沒給客戶的那一張
window.PmQuote = (function () {
    const drafts = {};
    // 只留數字：去掉逗號、空白，全形換成半形
    const plain = (words) => words.normalize('NFKC').replace(/[,\s]/g, '');
    // 整數：格子裡是整數就拿來算，不是就沒有
    const whole = (words) => (/^\d{1,10}$/.test(plain(words)) ? BigInt(plain(words)) : null);
    // 金額的字：三位一個逗號，算不出來寫「—」
    const money = (value) => (value === null ? '—' : value.toLocaleString('en-US'));

    // 整理數字：是整數就加上逗號，不是就照原樣
    const tidy = (words) => (whole(words) === null ? words : money(whole(words)));

    // 接上報價分頁：id 是哪一個案件；load 拿最新的內容；send 送出；done 存好、刪好之後重畫面板；hold 是表單開著時要做的事
    return ({ pane, id, load, send, done, hold }) => {
        // 找元素：這一個分頁裡的元素
        const one = (pick) => pane.querySelector(pick);
        const form = () => one('#FormDataSheet');
        const items = () => [...pane.querySelectorAll('#pmItems > .pm-item')];
        // 找格子：一項裡的某一格
        const cell = (item, key) => item.querySelector('[data-cell="' + key + '"]');
        const key = () => id + '/' + form().dataset.sheet;
        let gone = null;
        let busy = false;
        // was：打開時看到的每一項，儲存時一起送，只改自己動過的
        let was = [];

        // 現在填的：表單裡每一格的值
        const Read = () => ({
            valid_until: one('#pmUntil').value,
            template_id: String(one('#pmTemplate')?.value ?? form().dataset.template),
            items: items().map((item) => ({ id: item.dataset.item || null, name: cell(item, 'name').value.trim(), quantity: plain(cell(item, 'quantity').value), price: plain(cell(item, 'price').value) }))
        });
        // 先帶的：表單一打開時每一格的值
        const Origin = () => ({ valid_until: form().dataset.valid, template_id: form().dataset.template, items: JSON.parse(form().dataset.start) });

        // 算金額：每一項的小計和合計，只剩一項時不能再刪
        const Count = () => {
            const sums = items().map((item) => {
                const [quantity, price] = [whole(cell(item, 'quantity').value), whole(cell(item, 'price').value)];
                const sum = quantity === null || price === null ? null : quantity * price;
                item.querySelector('output').textContent = money(sum);
                item.querySelector('[data-quote="away"]').disabled = items().length === 1;
                return sum;
            });
            one('#pmTotal').textContent = money(sums.includes(null) ? null : sums.reduce((all, sum) => all + sum, 0n));
        };
        // 記住填到一半的：跟先帶的不一樣才記，下次打開還在；打開時看到的每一項一起記
        const Keep = () => {
            const now = Read();
            if (JSON.stringify(now) === JSON.stringify(Origin())) { delete drafts[key()]; was = now.items; } else drafts[key()] = { ...now, was };
        };
        // 做一項：照值放好每一格
        const Item = (value) => {
            const item = document.getElementById('pmItem').content.firstElementChild.cloneNode(true);
            const { id: known, ...cells } = value;
            if (known) item.dataset.item = known;
            Object.entries(cells).forEach(([name, words]) => { cell(item, name).value = name === 'name' ? words : tidy(words); });
            return item;
        };
        // 放進表單：把一組值放進每一格
        const Fill = (values) => {
            one('#pmItems').replaceChildren(...values.items.map(Item));
            one('#pmUntil').value = values.valid_until;
            if (one('#pmTemplate')) one('#pmTemplate').value = values.template_id;
            Fault([]);
            Gone(null);
            Count();
        };
        // 寫原因：填錯的那一格標紅框，下面寫要填什麼
        const Fault = (faults) => {
            pane.querySelectorAll('.pm-form .is-invalid').forEach((input) => { input.classList.remove('is-invalid'); input.removeAttribute('aria-invalid'); });
            pane.querySelectorAll('.pm-form [data-bad]').forEach((field) => field.removeAttribute('data-bad'));
            pane.querySelectorAll('.pm-form [data-fault], .pm-fault').forEach((line) => { line.textContent = ''; });
            faults.forEach(({ field, message }) => {
                const [part, at, name] = field.split('.');
                const input = name && cell(items()[at], name);
                const line = input ? items()[at].querySelector('.pm-fault') : one('[data-fault="' + part + '"]') || one('[data-fault=""]');
                line.textContent += (line.textContent === '' ? '' : '；') + message;
                if (input) { input.classList.add('is-invalid'); input.setAttribute('aria-invalid', 'true'); } else line.previousElementSibling?.setAttribute('data-bad', '');
            });
        };
        // 剛刪掉的一項：寫刪了哪一項，按「復原」放回原來的位置
        const Gone = (what) => {
            gone = what;
            one('[data-role="gone"]').textContent = what ? '已刪掉' + (cell(what.item, 'name').value.trim() === '' ? '一項' : '「' + cell(what.item, 'name').value.trim() + '」') : '';
            one('[data-quote="back"]').hidden = !what;
        };
        // 移一格：跟前面或後面那一項對調
        const Move = (item, way) => {
            const next = way < 0 ? item.previousElementSibling : item.nextElementSibling;
            if (!next) return false;
            if (way < 0) item.after(next); else item.before(next);
            return true;
        };
        // 打開表單：放上次沒存的，沒有就放先帶的
        const Open = () => {
            const kept = drafts[key()];
            was = kept ? kept.was : Origin().items;
            Fill(kept || Origin());
            one('[data-role="draft"]').hidden = !kept;
            form().hidden = false;
            one('#pmQuoteBar').hidden = true;
            one('[data-sheet="' + form().dataset.sheet + '"]:not(#FormDataSheet)')?.setAttribute('hidden', '');
            hold(true);
            pane.scrollTop = 0;
            cell(items()[0], items()[0] && cell(items()[0], 'price').value === '' ? 'price' : 'name').focus({ preventScroll: true });
        };
        // 換上內容：把站台回的一段畫進分頁
        const Draw = (html) => { pane.innerHTML = html; hold(false); };
        // 送出中：按的那一顆轉圈，送完恢復
        const Busy = (button, on) => {
            busy = on;
            button.setAttribute('aria-busy', String(on));
            button.querySelector('[data-sending]')?.remove();
            button.querySelectorAll('svg').forEach((one) => one.toggleAttribute('hidden', on));
            if (on) button.insertAdjacentHTML('afterbegin', '<span class="spinner-border spinner-border-sm flex-shrink-0" data-sending aria-hidden="true"></span>');
        };
        // 儲存：送出整張，填錯的寫在那一格，存好重畫面板
        const Save = async () => {
            if (busy) return;
            const button = one('[data-quote="save"]');
            const sheet = Number(form().dataset.sheet);
            const now = Read();
            Busy(button, true);
            const back = await send('sheet', { id, sheet, ...now, was, template_id: Number(now.template_id) || null });
            Busy(button, false);
            if (back.kind !== 'success') {
                Fault(back.faults?.length > 0 ? back.faults : [{ field: '', message: back.message }]);
                (one('.pm-form .is-invalid') || one('.pm-form [data-bad] button'))?.focus();
                return;
            }
            delete drafts[key()];
            done(back.message);
        };

        pane.addEventListener('input', (event) => {
            if (!event.target.closest('#FormDataSheet')) return;
            if (event.target.classList.contains('is-invalid')) {
                event.target.classList.remove('is-invalid');
                event.target.removeAttribute('aria-invalid');
                const item = event.target.closest('.pm-item');
                if (!item.querySelector('.is-invalid')) item.querySelector('.pm-fault').textContent = '';
            }
            Count();
            Keep();
        });
        pane.addEventListener('focusout', (event) => {
            if (!event.target.matches('[data-cell="quantity"], [data-cell="price"]')) return;
            event.target.value = tidy(event.target.value);
        });
        pane.addEventListener('change', (event) => {
            const field = event.target.closest('#FormDataSheet :is(date-time-field, combo-field)');
            if (!field) return;
            field.removeAttribute('data-bad');
            field.nextElementSibling.textContent = '';
            Keep();
        });
        pane.addEventListener('keydown', (event) => {
            const grip = event.target.closest('[data-quote="grip"]');
            const way = { ArrowUp: -1, ArrowDown: 1 }[event.key];
            if (grip && way) { event.preventDefault(); Move(grip.closest('.pm-item'), way); Keep(); }
            if (event.key === 'Enter' && !event.isComposing && event.target.matches('[data-cell]')) { event.preventDefault(); Save(); }
        });
        pane.addEventListener('pointerdown', (event) => {
            const grip = event.target.closest('[data-quote="grip"]');
            if (!grip || event.button !== 0) return;
            const item = grip.closest('.pm-item');
            // 拖過一半：拖到隔壁那一項的一半，就跟它對調
            const Drag = (now) => {
                const [up, down] = [item.previousElementSibling, item.nextElementSibling].map((next) => next && next.getBoundingClientRect());
                if (up && now.clientY < up.top + up.height / 2) Move(item, -1);
                else if (down && now.clientY > down.top + down.height / 2) Move(item, 1);
            };
            grip.setPointerCapture(event.pointerId);
            item.toggleAttribute('data-moving', true);
            grip.addEventListener('pointermove', Drag);
            grip.addEventListener('lostpointercapture', () => {
                grip.removeEventListener('pointermove', Drag);
                item.toggleAttribute('data-moving', false);
                Keep();
            }, { once: true });
        });
        pane.addEventListener('click', async (event) => {
            const button = event.target.closest('button[data-quote]');
            if (!button) return;
            const sheet = button.closest('article');
            // 要不要刪：換成確認那幾顆，或換回來
            const Ask = (on) => {
                sheet.querySelector('[data-quote="acts"]').hidden = on;
                sheet.querySelector('[data-quote="sure"]').hidden = !on;
                sheet.querySelector('[data-quote="' + (on ? 'keep' : 'ask') + '"]').focus();
            };
            await ({
                grip: () => {},
                open: Open,
                edit: Open,
                shut: async () => { await load(); one('[data-quote="open"]:not([hidden]), [data-quote="edit"]:not([hidden])')?.focus(); },
                origin: () => { Fill(Origin()); was = Origin().items; one('[data-role="draft"]').hidden = true; Keep(); },
                add: () => {
                    const item = Item({ name: '', quantity: '1', price: '' });
                    one('#pmItems').append(item);
                    Count();
                    Keep();
                    cell(item, 'name').focus();
                },
                away: () => {
                    const item = button.closest('.pm-item');
                    const next = item.nextElementSibling || item.previousElementSibling;
                    Gone({ item, at: items().indexOf(item) });
                    item.remove();
                    Count();
                    Keep();
                    next.querySelector('[data-quote="away"]:enabled, [data-cell="name"]').focus();
                },
                back: () => {
                    const { item, at } = gone;
                    if (items()[at]) items()[at].before(item); else one('#pmItems').append(item);
                    Gone(null);
                    Count();
                    Keep();
                    cell(item, 'name').focus();
                },
                save: Save,
                ask: () => Ask(true),
                keep: () => Ask(false),
                drop: async () => {
                    if (busy) return;
                    Busy(button, true);
                    const back = await send('drop', { id, sheet: Number(sheet.dataset.sheet) });
                    Busy(button, false);
                    if (back.kind === 'success') { delete drafts[id + '/' + sheet.dataset.sheet]; done(back.message); return; }
                    Ask(false);
                    const line = sheet.querySelector('[data-quote="fault"]');
                    line.textContent = back.message;
                    line.hidden = false;
                }
            })[button.dataset.quote]();
        });

        return { Draw, get open() { return Boolean(form() && !form().hidden); } };
    };
})();
