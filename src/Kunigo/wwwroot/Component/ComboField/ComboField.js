// ComboField.js｜<combo-field>：全站共用的下拉選單，取代瀏覽器自己的 select
class ComboField extends HTMLElement {
    // 放進畫面：畫出來，開始聽點外面、捲動、視窗大小
    connectedCallback() {
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => this.Ready(), { once: true });
        else this.Ready();

        this.away = this.away ?? ((event) => { if (this.keep && !this.contains(event.target)) this.Close(); });
        this.follow = this.follow ?? ((event) => { if (this.keep && !this.pop.hidden && !(event.target instanceof Element && this.contains(event.target))) this.Place(); });
        document.addEventListener('mousedown', this.away);
        document.addEventListener('focusin', this.away);
        document.addEventListener('scroll', this.follow, true);
        window.addEventListener('resize', this.follow);
    }

    // 拿出畫面：不再聽點外面、捲動、視窗大小
    disconnectedCallback() {
        document.removeEventListener('mousedown', this.away);
        document.removeEventListener('focusin', this.away);
        document.removeEventListener('scroll', this.follow, true);
        window.removeEventListener('resize', this.follow);
    }

    // 準備：還沒畫就畫，同一顆只畫一次
    Ready() {
        if (!this.keep) this.Draw();
    }

    // 畫：觸發鈕、藏起來的 input、清單（打字格、新增那一列、每一項、找不到時的一行）
    Draw() {
        const items = [...this.querySelectorAll('option')].map(one => ({ value: one.value, label: one.textContent.trim(), icon: one.dataset.icon || '', level: Number(one.dataset.level) || 0, hint: one.dataset.hint || '', title: one.title || '', find: one.dataset.find || '' }));
        this.template = this.getAttribute('template') || '{}';
        this.creatable = this.hasAttribute('create');
        this.typed = this.hasAttribute('search');
        this.act = this.getAttribute('act') || '新增「{}」';

        this.innerHTML = `
            <div class="cbf">
                <button type="button" class="form-select cbf-trigger" aria-haspopup="listbox" aria-expanded="false"><span class="cbf-text text-truncate"></span></button>
                <input type="hidden" />
                <div class="cbf-pop" popover="manual" hidden>
                    <label class="cbf-new"><svg aria-hidden="true" xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="lucide lucide-search"><circle cx="11" cy="11" r="8"></circle><path d="m21 21-4.3-4.3"></path></svg><input type="text" class="cbf-type" autocomplete="off" maxlength="40" /></label>
                    <div class="cbf-make" role="option" hidden><svg aria-hidden="true" xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="lucide">${this.act.startsWith('找') ? '<circle cx="11" cy="11" r="8"></circle><path d="m21 21-4.3-4.3"></path>' : '<path d="M5 12h14"></path><path d="M12 5v14"></path>'}</svg><span class="text-break"></span></div>
                    <ul class="cbf-list" role="listbox" tabindex="-1"></ul>
                    <small class="cbf-none" hidden></small>
                </div>
            </div>`;

        if (this.typed) {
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
        }
        this.trigger = this.querySelector('.cbf-trigger');
        this.text = this.querySelector('.cbf-text') || document.createElement('span');
        this.keep = this.querySelector('input[type="hidden"]');
        this.pop = this.querySelector('.cbf-pop');
        this.box = this.querySelector('.cbf-new');
        this.type = this.typed ? this.trigger : this.querySelector('.cbf-type');
        this.make = this.querySelector('.cbf-make');
        this.list = this.querySelector('.cbf-list');
        this.none = this.querySelector('.cbf-none');

        this.trigger.classList.toggle('form-select-sm', this.getAttribute('size') === 'sm');
        this.trigger.id = this.getAttribute('fid') || '';
        this.text.dataset.empty = this.getAttribute('empty') || '';
        this.keep.name = this.name;
        this.type.placeholder = this.getAttribute('placeholder') || (this.creatable ? '搜尋或新增…' : '搜尋…');
        this.type.maxLength = Number(this.getAttribute('maxlength')) || 40;
        this.type.setAttribute('aria-label', '搜尋' + (this.getAttribute('label') || ''));

        this.Fill(items);
        this.value = this.getAttribute('value') || '';
        this.disabled = this.hasAttribute('disabled');

        this.trigger.addEventListener('click', () => {
            if (this.pop.hidden) this.Open();
            else if (!this.typed) this.Close();
        });
        this.pop.addEventListener('mousedown', (event) => {
            const one = event.target.closest('.cbf-item, .cbf-make');
            if (!one) return;
            event.preventDefault();
            this.Pick(one);
        });
        this.type.addEventListener('input', () => {
            if (this.pop.hidden) this.Open();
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
        const held = this.items.find(one => one.value === text);
        const shown = held ? held.label : text.slice(parts[0].length, text.length - (parts[1] || '').length);
        this.text.textContent = shown;
        if (this.typed && !this.typing) this.trigger.value = text === '' ? '' : shown;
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

    // 換掉整份清單：每一項 { value, label, hint, title, icon, level }，level 是第幾層、照層級往右縮排，一項一列；選著的值不動，觸發鈕的字照新的清單重寫
    Fill(items) {
        this.Ready();
        this.items = items.map(one => ({ icon: '', level: 0, hint: '', title: '', find: '', ...one }));
        this.list.replaceChildren(...this.items.map((one, seat) => {
            const row = document.createElement('li');
            row.className = 'cbf-item';
            row.setAttribute('role', 'option');
            row.dataset.seat = seat;
            row.style.setProperty('--cbf-level', one.level);
            row.title = one.title;
            row.innerHTML = '<span class="text-break"></span><small class="cbf-hint"></small>';
            if (one.icon) {
                const mark = document.createElement('i');
                mark.setAttribute('data-lucide', one.icon);
                mark.setAttribute('aria-hidden', 'true');
                row.prepend(mark);
            }
            row.querySelector('span').textContent = one.label;
            row.querySelector('.cbf-hint').textContent = one.hint;
            return row;
        }));
        if (this.items.some(one => one.icon)) window.lucide.createIcons();
        this.box.hidden = this.typed || !(this.creatable || this.hasAttribute('finder') || this.items.length > 10);
        this.value = this.keep.value;
        if (!this.pop.hidden) this.Filter();
    }

    // 打開：清空打字格、清單全部列出；有打字格焦點就移過去，沒有就留在觸發鈕
    Open() {
        this.typing = false;
        if (this.typed) this.trigger.select();
        else this.type.value = '';
        this.pop.hidden = false;
        this.pop.togglePopover(true);
        this.trigger.setAttribute('aria-expanded', 'true');
        this.Filter();
        if (!this.box.hidden) this.type.focus();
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
        this.list.style.maxHeight = Math.max(Math.min(tall, (up ? room.above : room.below) - rest), 0) + 'px';
        this.list.scrollTop = seen;
        this.pop.style.minWidth = 'max(' + box.width + 'px, 14rem)';
        Object.assign(this.pop.style, {
            top: (up ? box.top - 4 - this.pop.offsetHeight : box.bottom + 4) + 'px',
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
        const next = typed === '' ? '' : this.template.replace('{}', () => typed);
        if (this.typed && this.typing && (typed === '' || this.creatable) && next !== this.keep.value) {
            this.value = next;
            this.dispatchEvent(new Event('change', { bubbles: true }));
        }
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
        this.Choose(row === this.make ? this.template.replace('{}', () => this.type.value.trim()) : this.items[row.dataset.seat].value);
    }

    // 看得到的每一列，由上到下：新增那一列、對得上的每一項
    Shown() {
        return [this.make, ...this.list.querySelectorAll('.cbf-item')].filter(one => !one.hidden);
    }

    // 打字：只留名字對得上的；能新增、打的字和每一項都不一樣時多一列新增；一列都沒有就寫找不到
    Filter() {
        const typed = this.typed && !this.typing ? '' : this.type.value.trim();
        const word = typed.toLowerCase();
        this.list.querySelectorAll('.cbf-item').forEach(one => { one.hidden = ![this.items[one.dataset.seat].label, this.items[one.dataset.seat].find].some(text => text.toLowerCase().includes(word)); });
        this.make.hidden = !(this.creatable && word !== '' && !this.items.some(one => one.label.toLowerCase() === word));
        this.make.querySelector('span').textContent = this.act.replace('{}', () => typed);
        const rows = this.Shown().filter(one => one !== this.make);
        this.none.hidden = this.Shown().length > 0;
        this.none.textContent = word === '' ? '沒有選項' : '找不到「' + typed + '」';
        const held = word === '' && rows.find(one => this.items[one.dataset.seat].value === this.value);
        this.Light(this.typed && !this.make.hidden ? this.make : held || rows[0] || this.Shown()[0]);
        this.Place();
    }

    // 亮起：鍵盤選到的那一列亮起來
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
        const moves = this.pop.hidden ? {
            ArrowDown: () => this.Open(),
            ArrowUp: () => this.Open(),
        } : {
            ArrowDown: () => this.Light(shown[Math.min(at + 1, shown.length - 1)]),
            ArrowUp: () => this.Light(shown[Math.max(at - 1, 0)]),
            Enter: () => { if (shown[at]) this.Pick(shown[at]); },
            Escape: () => { this.typing = false; this.Close(); this.trigger.focus(); },
        };
        const move = moves[event.key];
        if (!move || this.trigger.disabled) return;
        event.preventDefault();
        event.stopPropagation();
        move();
    }
}

customElements.define('combo-field', ComboField);
