// DateTimeField.js｜<date-time-field>：日期與時間選在同一顆，取代原生 input[type=datetime-local]
class DateTimeField extends HTMLElement {
    // 放進畫面：照屬性決定單日、區間或月份，畫出來
    connectedCallback() {
        this.range = this.getAttribute('mode') === 'range';
        this.monthly = this.getAttribute('mode') === 'month';
        this.clock = this.getAttribute('time') !== 'off' && !this.monthly;
        this.en = this.getAttribute('locale') === 'en';
        this.size = this.getAttribute('size') || 'md';

        var now = new Date();
        this.today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        this.at = { year: now.getFullYear(), month: now.getMonth(), page: now.getFullYear() - (now.getFullYear() % 12) };
        this.view = 'day';

        this.pick = { day: null, hour: 9, minute: 0 };
        this.span = { begin: null, end: null, hover: null, beginHour: 9, beginMinute: 0, endHour: 17, endMinute: 30 };

        this.Draw();

        var given = this.range ? [this.getAttribute('begin-value'), this.getAttribute('end-value')] : [this.getAttribute('value')];
        this.keeps.forEach((one, seat) => { one.value = given[seat] || ''; });
        this.Read();

        this.away = (event) => {
            if (!this.contains(event.target)) this.Close();
        };
        document.addEventListener('mousedown', this.away);
    }

    // 拿出畫面：不再聽點外面
    disconnectedCallback() {
        document.removeEventListener('mousedown', this.away);
    }

    // 這一顆的樣子：觸發鈕、面板、跟著表單送出的隱藏欄位
    Draw() {
        var names = this.range
            ? [this.getAttribute('begin-name') || 'begin_at', this.getAttribute('end-name') || 'end_at']
            : [this.getAttribute('name') || ''];

        this.innerHTML = `
            <div class="dtf" data-size="${this.size}" data-time="${this.clock ? 'on' : 'off'}" data-filled="false">
                ${this.hasAttribute('label') ? `<label class="dtf-label">${this.getAttribute('label')}</label>` : ''}
                <div class="dtf-anchor">
                    <button type="button" class="dtf-trigger"${this.hasAttribute('fid') ? ` id="${this.getAttribute('fid')}"` : ''}>
                        <span class="dtf-face">
                            <svg viewBox="0 0 24 24" fill="none"><rect x="3" y="4" width="18" height="17" rx="2" stroke="currentColor" stroke-width="1.8"></rect><line x1="3" y1="9" x2="21" y2="9" stroke="currentColor" stroke-width="1.8"></line><line x1="8" y1="2" x2="8" y2="6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"></line><line x1="16" y1="2" x2="16" y2="6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"></line></svg>
                            <span class="dtf-text"></span>
                        </span>
                        <span class="dtf-tail">
                            <span class="dtf-wipe" role="button" aria-label="清除">
                                <svg viewBox="0 0 24 24" fill="none"><line x1="6" y1="6" x2="18" y2="18" stroke="currentColor" stroke-width="2" stroke-linecap="round"></line><line x1="18" y1="6" x2="6" y2="18" stroke="currentColor" stroke-width="2" stroke-linecap="round"></line></svg>
                            </span>
                            <svg class="dtf-chevron" viewBox="0 0 24 24" fill="none"><polyline points="6 9 12 15 18 9" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"></polyline></svg>
                        </span>
                    </button>

                    <div class="dtf-pop" popover="manual" hidden>
                        <div class="dtf-body">
                            <div class="dtf-cal">
                                <div class="dtf-nav">
                                    <button type="button" class="dtf-step dtf-prev" aria-label="上一個"><svg viewBox="0 0 24 24" fill="none" width="16" height="16"><polyline points="15 6 9 12 15 18" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"></polyline></svg></button>
                                    <span class="dtf-heads"></span>
                                    <button type="button" class="dtf-step dtf-next" aria-label="下一個"><svg viewBox="0 0 24 24" fill="none" width="16" height="16"><polyline points="9 6 15 12 9 18" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"></polyline></svg></button>
                                </div>
                                <div class="dtf-view"></div>
                            </div>
                            <div class="dtf-side"></div>
                        </div>
                        <div class="dtf-foot">
                            <button type="button" class="dtf-today">${this.monthly ? (this.en ? 'This month' : '這個月') : (this.en ? 'Today' : '今天')}</button>
                            <span class="dtf-gap"></span>
                            <button type="button" class="dtf-cancel">${this.en ? 'Clear' : '清除'}</button>
                            <button type="button" class="dtf-done">${this.en ? 'Done' : '確定'}</button>
                        </div>
                    </div>
                </div>
                ${names.map(one => `<input type="hidden" name="${one}" />`).join('')}
            </div>`;

        this.box = this.querySelector('.dtf');
        this.pop = this.querySelector('.dtf-pop');
        this.keeps = Array.from(this.querySelectorAll('input[type="hidden"]'));

        this.querySelector('.dtf-trigger').addEventListener('click', () => this.Toggle());
        this.querySelector('.dtf-wipe').addEventListener('click', (event) => { event.stopPropagation(); this.Wipe(); });
        this.querySelector('.dtf-prev').addEventListener('click', () => this.Step(-1));
        this.querySelector('.dtf-next').addEventListener('click', () => this.Step(1));
        this.querySelector('.dtf-today').addEventListener('click', () => this.Today());
        this.querySelector('.dtf-cancel').addEventListener('click', () => this.Wipe());
        this.querySelector('.dtf-done').addEventListener('click', () => this.Close());
        this.box.addEventListener('keydown', (event) => this.Key(event));
    }

    // 鍵盤：開著時按 Esc 收起、回到欄位；這個鍵不再往外傳，外面的面板、對話框不會跟著關
    Key(event) {
        if (event.key !== 'Escape' || this.pop.hidden) return;
        event.preventDefault();
        event.stopPropagation();
        this.Close();
        this.querySelector('.dtf-trigger').focus();
    }

    // 開關：開的時候回到日檢視（只選月份的是月檢視）並移到選到的那個月，一次只開一顆
    Toggle() {
        Array.from(document.querySelectorAll('date-time-field'))
            .filter(one => one !== this)
            .forEach(one => one.Close());

        this.view = this.monthly ? 'month' : 'day';
        var picked = this.range ? this.span.begin : this.pick.day;
        if (picked) {
            this.at.year = picked.getFullYear();
            this.at.month = picked.getMonth();
        }

        this.pop.hidden = !this.pop.hidden;
        this.pop.togglePopover(!this.pop.hidden);
        this.Paint();
        this.Place();
    }

    // 面板放哪裡：量觸發鈕的位置，下面放不下就往上開，右邊超出就往左收
    Place() {
        if (this.pop.hidden) return;

        var at = this.querySelector('.dtf-trigger').getBoundingClientRect();
        var size = this.pop.getBoundingClientRect();
        var below = window.innerHeight - at.bottom;

        this.pop.style.top = (below > size.height + 12 ? at.bottom + 8 : Math.max(8, at.top - size.height - 8)) + 'px';
        this.pop.style.left = Math.max(8, Math.min(at.left, window.innerWidth - size.width - 8)) + 'px';
    }

    // 收起：收起面板
    Close() {
        this.pop.hidden = true;
        this.pop.togglePopover(false);
    }

    // 上一個／下一個：日檢視換月、月檢視換年、年檢視換那一疊十二年
    Step(way) {
        var move = {
            day: () => {
                var month = this.at.month + way;
                this.at.year += Math.floor(month / 12);
                this.at.month = ((month % 12) + 12) % 12;
            },
            month: () => { this.at.year += way; },
            year: () => { this.at.page += way * 12; }
        };

        move[this.view]();
        this.Paint();
    }

    // 點日曆上的一天：單日就是選它；區間是先點開始、再點結束，點反了就對調
    Choose(day) {
        var held = this.span.begin;

        if (!this.range) {
            this.pick.day = day;
            this.at.year = day.getFullYear();
            this.at.month = day.getMonth();
        } else if (!held || this.span.end) {
            Object.assign(this.span, { begin: day, end: null, hover: null });
        } else {
            Object.assign(this.span, { begin: day < held ? day : held, end: day < held ? held : day, hover: null });
        }
        this.Write();
        this.Paint();
    }

    // 今天：畫面跳回這個月，單日模式順便選今天，只選月份的選這個月
    Today() {
        this.view = this.monthly ? 'month' : 'day';
        this.at.year = this.today.getFullYear();
        this.at.month = this.today.getMonth();
        if (!this.range) this.pick.day = this.monthly ? new Date(this.today.getFullYear(), this.today.getMonth(), 1) : this.today;
        this.Write();
        this.Paint();
    }

    // 清除：清掉選的值
    Wipe() {
        this.pick.day = null;
        this.span.begin = null;
        this.span.end = null;
        this.span.hover = null;
        this.Write();
        this.Paint();
    }

    // 重畫：畫面上的每一塊照現在的狀態重畫
    Paint() {
        var pad = (one) => String(one).padStart(2, '0');
        var months = this.en
            ? ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
            : ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月'];

        var heads = this.querySelector('.dtf-heads');
        var yearLabel = this.en ? String(this.at.year) : this.at.year + '年';
        heads.innerHTML = {
            day: (this.en ? [months[this.at.month], yearLabel] : [yearLabel, months[this.at.month]])
                .map((one, seat) => `<button type="button" class="dtf-head" data-to="${(this.en ? ['month', 'year'] : ['year', 'month'])[seat]}">${one}<svg viewBox="0 0 24 24" fill="none"><polyline points="6 9 12 15 18 9" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"></polyline></svg></button>`)
                .join(''),
            month: `<button type="button" class="dtf-head" data-to="year">${yearLabel}</button>`,
            year: `<button type="button" class="dtf-head" data-to="year">${this.at.page} – ${this.at.page + 11}</button>`
        }[this.view];

        Array.from(heads.querySelectorAll('.dtf-head')).forEach(one => one.addEventListener('click', () => {
            this.view = one.dataset.to;
            this.at.page = this.at.year - (this.at.year % 12);
            this.Paint();
        }));

        this.querySelector('.dtf-view').innerHTML = { day: () => this.Days(), month: () => this.Cells(months, 'month'), year: () => this.Cells(null, 'year') }[this.view]();
        this.Wire();

        this.querySelector('.dtf-side').innerHTML = !this.clock ? '' : this.range ? this.Span() : this.Clock();
        this.Ticks();

        var show = this.Face(pad);
        this.querySelector('.dtf-text').textContent = show.text;
        this.box.dataset.filled = String(show.filled);
    }

    // 日檢視：前後補滿六週共 42 格
    Days() {
        var first = new Date(this.at.year, this.at.month, 1);
        var start = new Date(this.at.year, this.at.month, 1 - first.getDay());
        var week = this.en ? ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'] : ['日', '一', '二', '三', '四', '五', '六'];

        var cells = Array.from({ length: 42 }, (_, seat) => {
            var day = new Date(start.getFullYear(), start.getMonth(), start.getDate() + seat);

            return `<button type="button" class="dtf-day"
                data-at="${day.getFullYear()}-${day.getMonth()}-${day.getDate()}"
                data-out="${day.getMonth() !== this.at.month}"
                data-today="${day.toDateString() === this.today.toDateString()}"
                >${day.getDate()}</button>`;
        });

        return `<div class="dtf-week">${week.map(one => `<span>${one}</span>`).join('')}</div><div class="dtf-days">${cells.join('')}</div>`;
    }

    // 每一格標上選了哪一天、區間落在哪裡：只改標記，不重建按鈕。
    Mark() {
        var same = (a, b) => !!(a && b) && a.toDateString() === b.toDateString();
        var begin = this.span.begin;
        var end = this.span.end || (this.span.hover > begin ? this.span.hover : null);

        Array.from(this.querySelectorAll('.dtf-day')).forEach(one => {
            var parts = one.dataset.at.split('-').map(Number);
            var day = new Date(parts[0], parts[1], parts[2]);
            var isBegin = this.range && same(day, begin);
            var isEnd = this.range && same(day, end);
            var picked = this.range ? (isBegin || isEnd) : same(day, this.pick.day);

            one.dataset.span = String(!!(this.range && begin && end && day > begin && day < end));
            if (!picked) one.removeAttribute('data-pick');
            else if (!end || same(begin, end) || !this.range) one.dataset.pick = 'true';
            else one.dataset.pick = isBegin ? 'begin' : 'end';
        });
    }

    // 月或年檢視：一格一個
    Cells(months, kind) {
        var list = kind === 'month'
            ? months.map((one, seat) => ({ label: this.en ? one.slice(0, 3) : one, value: seat, picked: this.monthly ? !!this.pick.day && this.pick.day.getFullYear() === this.at.year && this.pick.day.getMonth() === seat : seat === this.at.month, now: seat === this.today.getMonth() && this.at.year === this.today.getFullYear() }))
            : Array.from({ length: 12 }, (_, seat) => ({ label: this.at.page + seat, value: this.at.page + seat, picked: this.at.page + seat === this.at.year, now: this.at.page + seat === this.today.getFullYear() }));

        return `<div class="dtf-cells">${list.map(one => `<button type="button" class="dtf-cell" data-kind="${kind}" data-value="${one.value}" data-pick="${one.picked}" data-today="${one.now}">${one.label}</button>`).join('')}</div>`;
    }

    // 接上動作：日曆上的每一顆接上動作
    Wire() {
        Array.from(this.querySelectorAll('.dtf-day')).forEach(one => {
            var parts = one.dataset.at.split('-').map(Number);
            var day = new Date(parts[0], parts[1], parts[2]);

            one.addEventListener('click', () => this.Choose(day));
            one.addEventListener('mouseenter', () => {
                if (!this.range || !this.span.begin || this.span.end) return;
                this.span.hover = day;
                this.Mark();
            });
        });

        this.Mark();

        Array.from(this.querySelectorAll('.dtf-cell')).forEach(one => one.addEventListener('click', () => {
            if (one.dataset.kind === 'year') {
                this.at.year = Number(one.dataset.value);
                this.view = 'month';
            } else if (this.monthly) {
                this.at.month = Number(one.dataset.value);
                this.pick.day = new Date(this.at.year, this.at.month, 1);
                this.Write();
                this.Close();
            } else {
                this.at.month = Number(one.dataset.value);
                this.view = 'day';
            }
            this.Paint();
        }));
    }

    // 單日的時分：可打字、可按 ↑ ↓、也可以點快選
    Clock() {
        var pad = (one) => String(one).padStart(2, '0');
        var hours = Array.from({ length: 24 }, (_, one) => `<button type="button" class="dtf-chip" data-set="hour" data-value="${one}" data-pick="${this.pick.hour === one}">${pad(one)}</button>`);
        var minutes = [0, 10, 20, 30, 40, 50].map(one => `<button type="button" class="dtf-chip" data-set="minute" data-value="${one}" data-pick="${this.pick.minute === one}">${pad(one)}</button>`);

        return `
            <div class="dtf-group">
                <span class="dtf-caption">${this.en ? 'TIME' : '時間'}</span>
                <div class="dtf-clock">
                    <input data-tick="hour" value="${pad(this.pick.hour)}" inputmode="numeric" maxlength="2" aria-label="時" />
                    <span class="dtf-colon">:</span>
                    <input data-tick="minute" value="${pad(this.pick.minute)}" inputmode="numeric" maxlength="2" aria-label="分" />
                </div>
                <span class="dtf-hint">${this.en ? 'Type any time or use ↑ ↓' : '可直接輸入任意時間，或按 ↑ ↓ 調整'}</span>
            </div>
            <div class="dtf-group">
                <span class="dtf-caption">${this.en ? 'HOUR' : '時'}</span>
                <div class="dtf-chips">${hours.join('')}</div>
            </div>
            <div class="dtf-group">
                <span class="dtf-caption">${this.en ? 'MINUTE' : '分'}</span>
                <div class="dtf-chips">${minutes.join('')}</div>
            </div>`;
    }

    // 區間的時分：開始與結束各一張小卡，底下寫這一段有多久
    Span() {
        var pad = (one) => String(one).padStart(2, '0');
        var day = (one) => !one ? '—' : (this.en ? `${one.getMonth() + 1}/${one.getDate()}/${one.getFullYear()}` : `${one.getFullYear()}年${one.getMonth() + 1}月${one.getDate()}日`);

        var card = (label, at, hourKey, minuteKey) => `
            <div class="dtf-card">
                <div class="dtf-card-head">
                    <span class="dtf-caption">${label}</span>
                    <span class="dtf-card-day">${day(at)}</span>
                </div>
                <div class="dtf-clock">
                    <input data-tick="${hourKey}" value="${pad(this.span[hourKey])}" inputmode="numeric" maxlength="2" aria-label="時" />
                    <span class="dtf-colon">:</span>
                    <input data-tick="${minuteKey}" value="${pad(this.span[minuteKey])}" inputmode="numeric" maxlength="2" aria-label="分" />
                </div>
            </div>`;

        return card(this.en ? 'START' : '開始', this.span.begin, 'beginHour', 'beginMinute')
            + card(this.en ? 'END' : '結束', this.span.end, 'endHour', 'endMinute')
            + this.Long()
            + `<span class="dtf-hint">${this.en ? 'Click a start date, then an end date.' : '在日曆上依序點選開始與結束日期'}</span>`;
    }

    // 這一段有多久：沒選完就寫還差什麼，選完了寫共幾天幾小時幾分，結束早於開始就照實說
    Long() {
        var begin = this.Moment(this.span.begin, this.span.beginHour, this.span.beginMinute);
        var end = this.Moment(this.span.end, this.span.endHour, this.span.endMinute);
        var minutes = (begin && end) ? Math.round((end - begin) / 60000) : null;

        var units = this.en ? ['d', 'h', 'm'] : [' 天', ' 小時', ' 分'];
        var long = [Math.floor(minutes / 1440), Math.floor((minutes % 1440) / 60), minutes % 60].map((one, seat) => one ? one + units[seat] : '').filter(one => one !== '').join(' ');

        var text = !begin ? (this.en ? 'Pick a start date' : '請選擇開始日期')
            : !end ? (this.en ? 'Pick an end date' : '請選擇結束日期')
            : minutes <= 0 ? (this.en ? 'End must be after start' : '結束時間需晚於開始時間')
            : (this.en ? 'Total ' : '共 ') + long;

        return `<span class="dtf-span" data-wrong="${minutes !== null && minutes <= 0}">${text}</span>`;
    }

    // 時分那幾格接上動作：打字、上下鍵、快選
    Ticks() {
        var limits = { hour: 24, minute: 60, beginHour: 24, beginMinute: 60, endHour: 24, endMinute: 60 };
        var hold = (key, value) => {
            var into = this.range ? this.span : this.pick;
            into[key] = ((value % limits[key]) + limits[key]) % limits[key];
            this.Write();
        };

        Array.from(this.querySelectorAll('[data-tick]')).forEach(one => {
            var key = one.dataset.tick;

            one.addEventListener('focus', () => one.select());
            one.addEventListener('input', () => {
                var typed = one.value.replace(/\D/g, '').slice(0, 2);
                one.value = typed;
                if (typed !== '') hold(key, Math.min(Number(typed), limits[key] - 1));
            });
            one.addEventListener('keydown', (event) => {
                if (event.key === 'Enter') one.blur();
                if (event.key !== 'ArrowUp' && event.key !== 'ArrowDown') return;
                event.preventDefault();
                hold(key, (this.range ? this.span : this.pick)[key] + (event.key === 'ArrowUp' ? 1 : -1));
                this.Paint();
            });
            one.addEventListener('blur', () => this.Paint());
        });

        Array.from(this.querySelectorAll('.dtf-chip')).forEach(one => one.addEventListener('click', () => {
            hold(one.dataset.set, Number(one.dataset.value));
            this.Paint();
        }));
    }

    // 觸發鈕上要寫什麼：沒選是提示字，選了是完整的日期與時間
    Face(pad) {
        var day = (one) => this.en ? `${pad(one.getMonth() + 1)}/${pad(one.getDate())}/${one.getFullYear()}` : `${one.getFullYear()}-${pad(one.getMonth() + 1)}-${pad(one.getDate())}`;
        var month = (one) => this.en ? `${pad(one.getMonth() + 1)}/${one.getFullYear()}` : `${one.getFullYear()} 年 ${one.getMonth() + 1} 月`;
        var clock = (hour, minute) => !this.clock ? '' : (this.en ? `${pad(((hour % 12) === 0) ? 12 : hour % 12)}:${pad(minute)} ${hour < 12 ? 'AM' : 'PM'}` : `${pad(hour)}:${pad(minute)}`);

        var filled = this.range ? !!(this.span.begin && this.span.end) : !!this.pick.day;
        var empty = this.hasAttribute('empty') ? this.getAttribute('empty')
            : this.monthly ? (this.en ? 'Select a month' : '選擇月份')
            : this.range ? (this.en ? 'Select date range' : '選擇日期區間')
            : this.clock ? (this.en ? 'Select date & time' : '選擇日期時間')
            : (this.en ? 'Select a date' : '選擇日期');
        if (!filled) return { text: empty, filled: false };

        var full = this.range
            ? `${day(this.span.begin)} ${clock(this.span.beginHour, this.span.beginMinute)}`.trim() + '  →  ' + `${day(this.span.end)} ${clock(this.span.endHour, this.span.endMinute)}`.trim()
            : `${this.monthly ? month(this.pick.day) : day(this.pick.day)} ${clock(this.pick.hour, this.pick.minute)}`.trim();

        return { text: full, filled: true };
    }

    // 時刻：日期加上時分湊成一個時刻
    Moment(day, hour, minute) {
        return day && new Date(day.getFullYear(), day.getMonth(), day.getDate(), hour, minute);
    }

    // 寫回隱藏欄位：格式與原生 datetime-local 一樣（只選月份的與原生 month 一樣），沒選就是空的
    Write() {
        var pad = (value) => String(value).padStart(2, '0');
        var text = (one) => {
            if (!one) return '';
            var month = `${one.getFullYear()}-${pad(one.getMonth() + 1)}`;
            if (this.monthly) return month;
            return `${month}-${pad(one.getDate())}` + (this.clock ? `T${pad(one.getHours())}:${pad(one.getMinutes())}` : '');
        };

        var moments = this.range
            ? [this.Moment(this.span.begin, this.span.beginHour, this.span.beginMinute), this.Moment(this.span.end, this.span.endHour, this.span.endMinute)]
            : [this.Moment(this.pick.day, this.pick.hour, this.pick.minute)];

        this.keeps.forEach((one, seat) => { one.value = text(moments[seat]); });
        this.dispatchEvent(new CustomEvent('change', { bubbles: true }));
    }

    // 讀回：從隱藏欄位把值讀回來（打開舊單時欄位是先填好的）
    Read() {
        var [first, last] = this.keeps.map(one => one.value ? new Date(one.value + (this.monthly ? '-01T00:00' : '')) : null);
        var midnight = (one) => one && new Date(one.getFullYear(), one.getMonth(), one.getDate());

        if (first) {
            this.at.year = first.getFullYear();
            this.at.month = first.getMonth();
        }
        if (this.range) {
            this.span.begin = midnight(first);
            this.span.end = midnight(last);
            if (first) Object.assign(this.span, { beginHour: first.getHours(), beginMinute: first.getMinutes() });
            if (last) Object.assign(this.span, { endHour: last.getHours(), endMinute: last.getMinutes() });
        } else {
            this.pick.day = midnight(first);
            if (first) Object.assign(this.pick, { hour: first.getHours(), minute: first.getMinutes() });
        }

        this.Paint();
    }

    // 外面讀寫這一顆的值：單日是一個字串，區間是兩個；還沒放進畫面時，單日的值在標記上
    get value() {
        if (!this.keeps) return this.getAttribute('value') || '';
        return this.range ? this.keeps.map(one => one.value) : this.keeps[0].value;
    }

    set value(given) {
        if (!this.keeps) { this.setAttribute('value', given || ''); return; }
        [].concat(given).forEach((one, seat) => { this.keeps[seat].value = one || ''; });
        this.Read();
    }
}

customElements.define('date-time-field', DateTimeField);
