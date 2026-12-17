// ComboField.js｜<combo-field>：全站共用的下拉選單，取代瀏覽器自己的 select
//
// 觸發鈕顯示目前選的那一項，點開是一張貼著它的清單，一項一列，亮著的那一列就是 Enter 會選的。
// 打字格在清單最上面，只在用得到時出現：能新增（create），或超過 10 項要找；打字時清單只留對得上的。
// 標記上有 search 時觸發鈕本身就是輸入框：打字時清單開在下面、只留對得上的，清單上面不放打字格。
// 能新增時，打的字和每一項都不一樣，打字格正下方多一列「新增「打的字」」（字可以由 act 換）。
// ↑ ↓ 在清單裡移動、Enter 選亮著的那一列、Esc 收起；點到、Tab 移到外面也收起。
// 清單是 popover，畫在瀏覽器最上層，貼在觸發鈕下方；下方放不下、上方比較寬才往上開。
// 畫面捲動、改大小時清單跟著觸發鈕走，不收起（手機點打字格跳出鍵盤時畫面會動，動了就收會打不了字）。
//
// 用法：
//   <combo-field name="type" value="smtp" label="種類" fid="senderType">
//       <option value="resend">Resend</option>
//       <option value="smtp">SMTP</option>
//   </combo-field>
//   label 是這個下拉的名字，讀螢幕的人聽到的是「名字：選的那一項」；fid 是觸發鈕的 id，給 <label for> 對。
//   empty 是還沒選時觸發鈕上淡淡寫的字；沒給 value 就是還沒選。size="sm" 時觸發鈕是小一號的 form-select。
//   create：有這個屬性才能打字新增一項；template 是新的一項值的樣子，{} 換成打的字，沒給就是打的字本身。
//   act 是打字格下面那一列的字，{} 換成打的字，沒給是「新增「{}」」；有給時那一列的圖示是放大鏡（例：查詢用的寫「找「{}」」）。
//   search：觸發鈕換成輸入框（例：查詢區）；選了一項輸入框寫那一項，清空輸入框再離開是選回值是空的那一項；同時有 create 時，打了字沒選就離開，打的字就是值。
//   placeholder 是打字格（或輸入框）的提示字；maxlength 是最多打幾個字，沒給是 40。
//   option 的 data-hint 是那一項後面的小字，title 是滑鼠停上去的說明，data-icon 是前面的圖示，data-find 是名字以外也拿來比對打的字的字（例：人名）。
//
// 值：跟著送出的是藏起來的 input（name 照標記上的），value 屬性也一起寫，樣式表可以照它選。
//     element.value 可讀可寫，使用者選了一項時發 change；element.name 是標記上的 name。
//     disabled 時藏起來的 input 一起停用，不送出。
//     Fill(items) 換掉整份清單，Rank(order) 重排清單的順序。
class ComboField extends HTMLElement {
    connectedCallback() {
        // 頁面還在讀的時候標籤剛出現，裡面的 option 還沒讀到：等頁面讀完才畫；在那之前有人來讀寫值，就在那時畫（Ready）
        ({
            true: () => document.addEventListener('DOMContentLoaded', () => this.Ready(), { once: true }),
            false: () => this.Ready(),
        })[String(document.readyState === 'loading')]();

        // 點到、Tab 移到外面就收起；畫面捲動、改大小時清單跟著觸發鈕走（清單自己捲不算）
        this.away = this.away ?? ((event) => [this.keep && !this.contains(event.target)].filter(Boolean).forEach(() => this.Close()));
        this.follow = this.follow ?? ((event) => [this.keep && !this.pop.hidden && !(event.target instanceof Element && this.contains(event.target))].filter(Boolean).forEach(() => this.Place()));
        document.addEventListener('mousedown', this.away);
        document.addEventListener('focusin', this.away);
        document.addEventListener('scroll', this.follow, true);
        window.addEventListener('resize', this.follow);
    }

    disconnectedCallback() {
        document.removeEventListener('mousedown', this.away);
        document.removeEventListener('focusin', this.away);
        document.removeEventListener('scroll', this.follow, true);
        window.removeEventListener('resize', this.follow);
    }

    // 還沒畫就畫；同一顆只畫一次
    Ready() {
        [this.keep].filter(one => !one).forEach(() => this.Draw());
    }

    // 畫：觸發鈕、藏起來的 input、清單（打字格、新增那一列、每一項、找不到時的一行）
    Draw() {
        // 標記上給的每一項：值、名字、圖示、後面的小字、說明
        const items = [...this.querySelectorAll('option')].map(one => ({ value: one.value, label: one.textContent.trim(), icon: one.dataset.icon || '', hint: one.dataset.hint || '', title: one.title || '', find: one.dataset.find || '' }));
        this.template = this.getAttribute('template') || '{}';
        this.creatable = this.hasAttribute('create');
        this.typed = this.hasAttribute('search');

        this.innerHTML = `
            <div class="cbf">
                <button type="button" class="form-select cbf-trigger" aria-haspopup="listbox" aria-expanded="false"><span class="cbf-text text-truncate"></span></button>
                <input type="hidden" />
                <div class="cbf-pop" popover="manual" hidden>
                    <label class="cbf-new"><svg aria-hidden="true" xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="lucide lucide-search"><circle cx="11" cy="11" r="8"></circle><path d="m21 21-4.3-4.3"></path></svg><input type="text" class="cbf-type" autocomplete="off" maxlength="40" /></label>
                    <div class="cbf-make" role="option" hidden><svg aria-hidden="true" xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="lucide lucide-plus"><path d="M5 12h14"></path><path d="M12 5v14"></path></svg><span class="text-break"></span></div>
                    <ul class="cbf-list" role="listbox" tabindex="-1"></ul>
                    <small class="cbf-none" hidden></small>
                </div>
            </div>`;

        // 觸發鈕換成輸入框：打的字就是找的字；前面一個放大鏡，後面不放下拉的箭頭
        [this.typed].filter(Boolean).forEach(() => {
            const field = document.createElement('input');
            field.type = 'text';
            field.className = 'form-control cbf-trigger';
            field.autocomplete = 'off';
            field.maxLength = Number(this.getAttribute('maxlength')) || 40;
            field.setAttribute('role', 'combobox');
            field.setAttribute('aria-autocomplete', 'list');
            field.setAttribute('aria-expanded', 'false');
            const wrap = document.createElement('label');
            wrap.className = 'cbf-field';
            wrap.innerHTML = this.querySelector('.cbf-new').innerHTML.replace(/<input[^>]*>/, '');
            wrap.append(field);
            this.querySelector('.cbf-trigger').replaceWith(wrap);
        });
        this.trigger = this.querySelector('.cbf-trigger');
        this.text = this.querySelector('.cbf-text') || document.createElement('span');
        this.keep = this.querySelector('input[type="hidden"]');
        this.pop = this.querySelector('.cbf-pop');
        this.box = this.querySelector('.cbf-new');
        this.type = this.typed ? this.trigger : this.querySelector('.cbf-type');
        this.make = this.querySelector('.cbf-make');
        this.list = this.querySelector('.cbf-list');
        this.none = this.querySelector('.cbf-none');

        // 清單會捲，瀏覽器會把會捲的框排進 Tab 的順序；標記上的 tabindex="-1" 讓 Tab 直接離開下拉、收起來
        // 標記上給的字一律當字放進去，不當標記
        this.trigger.classList.toggle('form-select-sm', this.getAttribute('size') === 'sm');
        this.trigger.id = this.getAttribute('fid') || '';
        this.text.dataset.empty = this.getAttribute('empty') || '';
        this.keep.name = this.name;
        this.type.placeholder = this.getAttribute('placeholder') || ['搜尋…', '搜尋或新增…'][Number(this.creatable)];
        this.type.maxLength = Number(this.getAttribute('maxlength')) || 40;
        this.type.setAttribute('aria-label', '搜尋' + (this.getAttribute('label') || ''));

        this.Fill(items);
        this.value = this.getAttribute('value') || '';
        this.disabled = this.hasAttribute('disabled');

        // 打開、收起、選一列、打字、鍵盤
        this.trigger.addEventListener('click', () => ({ true: () => this.Open(), false: () => [this.typed].filter(typed => !typed).forEach(() => this.Close()) })[this.pop.hidden]());
        this.pop.addEventListener('mousedown', (event) => [event.target.closest('.cbf-item, .cbf-make')].filter(one => one).forEach(one => { event.preventDefault(); this.Pick(one); }));
        this.type.addEventListener('input', () => {
            [this.pop.hidden].filter(Boolean).forEach(() => this.Open());
            this.typing = true;
            this.Filter();
        });
        this.addEventListener('keydown', (event) => this.Key(event));
    }

    // 標記上的 name：頁面照 name 找欄位、分辨是哪一個欄位變了
    get name() {
        return this.getAttribute('name') || '';
    }

    // 值：藏起來的 input 的值；寫入時屬性一起寫，觸發鈕換成那一項的名字（打的新一項就是打的字）
    get value() {
        this.Ready();
        return this.keep.value;
    }

    set value(text) {
        this.Ready();
        this.keep.value = text;
        this.keep.setAttribute('value', text);
        const parts = this.template.split('{}');
        const shown = this.items.filter(one => one.value === text).map(one => one.label)
            .concat([text.slice(parts[0].length, text.length - (parts[1] || '').length)])[0];
        this.text.textContent = shown;
        [this.typed && !this.typing].filter(Boolean).forEach(() => { this.trigger.value = [shown, ''][Number(text === '')]; });
        this.trigger.setAttribute('aria-label', [this.getAttribute('label'), shown].filter(one => one).join('：'));
    }

    // 停用：藏起來的 input 停用就不會送出
    get disabled() {
        this.Ready();
        return this.keep.disabled;
    }

    set disabled(on) {
        this.Ready();
        this.keep.disabled = on;
        this.trigger.disabled = on;
        this.toggleAttribute('disabled', on);
    }

    // 換掉整份清單：每一項 { value, label, hint, title, icon }，一項一列；選著的值不動，觸發鈕的字照新的清單重寫
    // 打字格只在用得到時出現：能新增，或超過 10 項；觸發鈕是輸入框時不放
    Fill(items) {
        this.Ready();
        this.items = items.map(one => ({ icon: '', hint: '', title: '', find: '', ...one }));
        this.list.replaceChildren(...this.items.map((one, seat) => {
            const row = document.createElement('li');
            row.className = 'cbf-item';
            row.setAttribute('role', 'option');
            row.dataset.seat = seat;
            row.title = one.title;
            row.innerHTML = '<span class="text-break"></span><small class="cbf-hint"></small>';
            [one.icon].filter(icon => icon).forEach(icon => {
                const mark = document.createElement('i');
                mark.setAttribute('data-lucide', icon);
                mark.setAttribute('aria-hidden', 'true');
                row.prepend(mark);
            });
            row.querySelector('span').textContent = one.label;
            row.querySelector('.cbf-hint').textContent = one.hint;
            return row;
        }));
        [this.items.some(one => one.icon)].filter(Boolean).forEach(() => window.lucide?.createIcons?.());
        this.box.hidden = this.typed || !(this.creatable || this.items.length > 10);
        this.value = this.keep.value;
        [this.pop.hidden].filter(shut => !shut).forEach(() => this.Filter());
    }

    // 打開：清空打字格、清單全部列出；有打字格焦點就移過去，沒有就留在觸發鈕
    Open() {
        this.typing = false;
        [this.typed].filter(typed => !typed).forEach(() => { this.type.value = ''; });
        [this.typed].filter(Boolean).forEach(() => this.trigger.select());
        this.pop.hidden = false;
        this.pop.togglePopover(true);
        this.trigger.setAttribute('aria-expanded', 'true');
        this.Filter();
        [this.type].filter(() => !this.box.hidden).forEach(one => one.focus());
    }

    // 位置：貼在觸發鈕下方，至少和它同寬；下方放不下、上方比較寬才往上開；清單高度不超過開的那一側，離畫面四邊至少 8
    Place() {
        const box = this.trigger.getBoundingClientRect();
        const room = { below: window.innerHeight - box.bottom - 12, above: box.top - 12 };
        const seen = this.list.scrollTop;
        this.list.style.maxHeight = '';
        const rest = this.pop.offsetHeight - this.list.offsetHeight;
        const tall = Math.ceil(this.list.getBoundingClientRect().height);
        const up = rest + tall > room.below && room.above > room.below;
        this.list.style.maxHeight = Math.max(Math.min(tall, [room.below, room.above][Number(up)] - rest), 0) + 'px';
        this.list.scrollTop = seen;
        this.pop.style.minWidth = 'max(' + box.width + 'px, 14rem)';
        Object.assign(this.pop.style, {
            top: [box.bottom + 4, box.top - 4 - this.pop.offsetHeight][Number(up)] + 'px',
            left: Math.max(8, Math.min(box.left, window.innerWidth - this.pop.offsetWidth - 8)) + 'px',
        });
    }

    // 排順序：照給的順序重排每一項，每一項後面小字寫依據；沒給到的照原本的順序排在後面
    Rank(order) {
        this.Ready();
        const seats = new Map(order.map((one, at) => [one.value, { at: at, hint: one.hint }]));
        const place = (row) => seats.get(this.items[row.dataset.seat].value)?.at ?? order.length + Number(row.dataset.seat);
        const rows = [...this.list.querySelectorAll('.cbf-item')].sort((a, b) => place(a) - place(b));
        rows.forEach(row => { row.querySelector('.cbf-hint').textContent = seats.get(this.items[row.dataset.seat].value)?.hint ?? ''; });
        this.list.append(...rows);
    }

    // 收起：觸發鈕是輸入框時，打了字又清空就選回值是空的那一項；能新增（create）的，打了字沒選就離開，打的字就是新的一項；其他時候輸入框寫回選著的那一項
    Close() {
        const typed = this.trigger.value.trim();
        const next = [[this.template.replace('{}', typed), ''][Number(typed === '')]].filter(() => this.typed && this.typing && (typed === '' || this.creatable));
        next.filter(one => one !== this.keep.value).forEach(one => {
            this.value = one;
            this.dispatchEvent(new Event('change', { bubbles: true }));
        });
        this.typing = false;
        this.value = this.keep.value;
        this.pop.hidden = true;
        this.pop.togglePopover(false);
        this.trigger.setAttribute('aria-expanded', 'false');
    }

    // 選一項：寫進值、發 change、收起、焦點回到觸發鈕
    Choose(text) {
        this.typing = false;
        this.value = text;
        this.dispatchEvent(new Event('change', { bubbles: true }));
        this.Close();
        this.trigger.focus();
    }

    // 選亮著或點到的那一列：新增那一列用打的字當新的一項，其他是那一項的值
    Pick(row) {
        this.Choose([this.template.replace('{}', this.type.value.trim())].filter(() => row === this.make)
            .concat([this.items[row.dataset.seat]].filter(one => one).map(one => one.value))[0]);
    }

    // 看得到的每一列，由上到下：新增那一列、對得上的每一項
    Shown() {
        return [this.make, ...this.list.querySelectorAll('.cbf-item')].filter(one => !one.hidden);
    }

    // 打字：只留名字對得上的；能新增、打的字和每一項都不一樣時多一列新增；一列都沒有就寫找不到
    // 亮著的那一列：還沒打字是現在選的那一項；打了字是第一個對得上的，一個都對不上才是新增那一列；觸發鈕是輸入框時打了字先亮「找「打的字」」那一列
    Filter() {
        const typed = [this.type.value.trim(), ''][Number(this.typed && !this.typing)];
        const word = typed.toLowerCase();
        this.list.querySelectorAll('.cbf-item').forEach(one => { one.hidden = ![this.items[one.dataset.seat].label, this.items[one.dataset.seat].find].some(text => text.toLowerCase().includes(word)); });
        this.make.hidden = !(this.creatable && word !== '' && !this.items.some(one => one.label.toLowerCase() === word));
        this.make.querySelector('span').textContent = '新增「' + typed + '」';
        const rows = this.Shown().filter(one => one !== this.make);
        this.none.hidden = this.Shown().length > 0;
        this.none.textContent = ['找不到「' + typed + '」', '沒有選項'][Number(word === '')];
        this.Light([this.make].filter(one => this.typed && !one.hidden).concat(rows.filter(one => word === '' && this.items[one.dataset.seat].value === this.value)).concat(rows).concat(this.Shown())[0]);
        this.Place();
    }

    // 亮起一列
    Light(one) {
        [this.make, ...this.list.querySelectorAll('.cbf-item')].forEach(each => {
            each.classList.toggle('active', each === one);
            each.setAttribute('aria-selected', String(each === one));
        });
        one?.scrollIntoView({ block: 'nearest' });
    }

    // 鍵盤：開著時 ↑ ↓ 移動、Enter 選亮著的那一列、Esc 收起；收著時 ↑ ↓ 打開。接手的鍵不再往外傳，外面的表單、對話框不會跟著動
    Key(event) {
        const shown = this.Shown();
        const at = shown.findIndex(one => one.classList.contains('active'));
        const moves = {
            false: {
                ArrowDown: () => this.Light(shown[Math.min(at + 1, shown.length - 1)]),
                ArrowUp: () => this.Light(shown[Math.max(at - 1, 0)]),
                Enter: () => [shown[at]].filter(one => one).forEach(one => this.Pick(one)),
                Escape: () => { this.typing = false; this.Close(); this.trigger.focus(); },
            },
            true: {
                ArrowDown: () => this.Open(),
                ArrowUp: () => this.Open(),
            },
        }[String(this.pop.hidden)];
        [moves[event.key]].filter(move => move && !this.trigger.disabled).forEach(move => { event.preventDefault(); event.stopPropagation(); move(); });
    }
}

customElements.define('combo-field', ComboField);
