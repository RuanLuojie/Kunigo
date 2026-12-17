// DateTimeField.js｜<date-time-field>：日期與時間選在同一顆，取代原生 input[type=datetime-local]
//
// 照「datetime-local 套件設計」的 DateTimeField 做（另加只選月份的一種）：觸發鈕顯示目前的值，點開是 540 寬的面板，
// 左邊日曆（日／月／年三種檢視），右邊時間（時分可打字、可按 ↑ ↓、也可以點快選），
// 底下一條「今天／清除／確定」。單日與區間兩種模式，尺寸 sm／md／lg，中文與英文兩種格式。
//
// 用法：
//   <date-time-field name="begin_at" label="開始"></date-time-field>
//   <date-time-field mode="range" begin-name="begin_at" end-name="end_at" label="起訖"></date-time-field>
//   <date-time-field mode="month" name="month" value="2026-09"></date-time-field>：只選月份，點開就是十二個月，值與原生 input[type=month] 一樣（2026-09）
//   empty="一直擋"：沒選時按鈕上寫的字，沒給就寫「選擇日期時間」這類提示
//   fid="f-due"：按鈕的 id，給外面的 <label for> 用
//   打開舊單時，存著的值寫在標記上：單日 value="2026-09-27"，區間 begin-value="…" end-value="…"
//
// 值：跟著送出的是藏起來的 input，格式與原生 datetime-local 一樣（2026-09-26T09:00），
//     所以表單那邊照欄位名字收，跟本來完全一樣。element.value 可讀可寫，變動時發 change。
class DateTimeField extends HTMLElement {
    connectedCallback() {
        // 同一顆只長一次
        [this.querySelector('.dtf')].filter(one => one).forEach(() => { throw new Error('already drawn'); });

        // 這一顆是單日還是區間、多大、哪一種格式
        this.range = this.getAttribute('mode') === 'range';
        this.monthly = this.getAttribute('mode') === 'month';
        this.clock = this.getAttribute('time') !== 'off' && !this.monthly;
        this.en = this.getAttribute('locale') === 'en';
        this.size = ['sm', 'lg'].filter(one => one === this.getAttribute('size')).concat(['md'])[0];

        // 今天，與畫面上正在看的那個月
        var now = new Date();
        this.today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        this.at = { year: now.getFullYear(), month: now.getMonth(), page: now.getFullYear() - (now.getFullYear() % 12) };
        this.view = 'day';

        // 選到的：單日一個日期加時分，區間兩個日期各自的時分
        this.pick = { day: null, hour: 9, minute: 0 };
        this.span = { begin: null, end: null, hover: null, beginHour: 9, beginMinute: 0, endHour: 17, endMinute: 30 };

        this.Draw();

        // 存著的值寫在標記上，先放進隱藏欄位，再照它畫出選好的樣子
        var given = this.range ? [this.getAttribute('begin-value'), this.getAttribute('end-value')] : [this.getAttribute('value')];
        this.keeps.forEach((one, seat) => { one.value = given[seat] || ''; });
        this.Read();

        // 點到外面就收起來
        this.away = (event) => {
            [this.contains(event.target)].filter(inside => !inside).forEach(() => this.Close());
        };
        document.addEventListener('mousedown', this.away);
    }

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
                ${[this.getAttribute('label')].filter(one => one).map(one => `<label class="dtf-label">${one}</label>`).join('')}
                <div class="dtf-anchor">
                    <button type="button" class="dtf-trigger"${[this.getAttribute('fid')].filter(one => one).map(one => ` id="${one}"`).join('')}>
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
                            <button type="button" class="dtf-today">${[this.en ? 'Today' : '今天', this.en ? 'This month' : '這個月'][Number(this.monthly)]}</button>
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
    }

    // 開或關；開的時候回到日檢視（只選月份的是月檢視），並把畫面移到選到的那個月。一次只開一顆。
    Toggle() {
        Array.from(document.querySelectorAll('date-time-field'))
            .filter(one => one !== this)
            .forEach(one => one.Close());

        this.view = ['day', 'month'][Number(this.monthly)];
        [this.range ? this.span.begin : this.pick.day].filter(one => one).forEach(one => {
            this.at.year = one.getFullYear();
            this.at.month = one.getMonth();
        });

        this.pop.hidden = !this.pop.hidden;
        this.pop.togglePopover(!this.pop.hidden);
        this.Paint();
        this.Place();
    }

    // 面板放哪裡：量觸發鈕的位置，下面放不下就往上開，右邊超出就往左收
    // 面板是 popover，畫在瀏覽器最上層：外層的 transform、捲動、裁切都管不到它，座標就是視窗座標
    Place() {
        [this.pop.hidden].filter(one => !one).forEach(() => {
            var at = this.querySelector('.dtf-trigger').getBoundingClientRect();
            var size = this.pop.getBoundingClientRect();
            var below = window.innerHeight - at.bottom;

            this.pop.style.top = (below > size.height + 12 ? at.bottom + 8 : Math.max(8, at.top - size.height - 8)) + 'px';
            this.pop.style.left = Math.max(8, Math.min(at.left, window.innerWidth - size.width - 8)) + 'px';
        });
    }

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
        var take = {
            single: () => {
                this.pick.day = day;
                this.at.year = day.getFullYear();
                this.at.month = day.getMonth();
            },
            range: () => {
                var held = this.span.begin;

                // 還沒有開始、或上一段已經選完：這一次點的就是新的開始
                var fresh = !held || !!this.span.end;

                // 點到開始之前：這一天變成開始，原本的開始變成結束
                var backwards = !fresh && day < held;

                this.span.begin = (fresh || backwards) ? day : held;
                this.span.end = [null, held, day][fresh ? 0 : (backwards ? 1 : 2)];
                this.span.hover = null;
            }
        };

        take[this.range ? 'range' : 'single']();
        this.Write();
        this.Paint();
    }

    // 今天：畫面跳回這個月，單日模式順便選今天，只選月份的選這個月
    Today() {
        this.view = ['day', 'month'][Number(this.monthly)];
        this.at.year = this.today.getFullYear();
        this.at.month = this.today.getMonth();
        [this.range].filter(one => !one).forEach(() => { this.pick.day = [this.today, new Date(this.today.getFullYear(), this.today.getMonth(), 1)][Number(this.monthly)]; });
        this.Write();
        this.Paint();
    }

    // 清掉選的值
    Wipe() {
        this.pick.day = null;
        this.span.begin = null;
        this.span.end = null;
        this.span.hover = null;
        this.Write();
        this.Paint();
    }

    // 畫面上的每一塊照現在的狀態重畫
    Paint() {
        var pad = (one) => String(one).padStart(2, '0');
        var months = this.en
            ? ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
            : ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月'];

        // 上面的標題：日檢視是年與月兩顆，月年檢視是一顆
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

        // 中間：日、月或年
        this.querySelector('.dtf-view').innerHTML = { day: () => this.Days(), month: () => this.Cells(months, 'month'), year: () => this.Cells(null, 'year') }[this.view]();
        this.Wire();

        // 右邊：單日一組時分，區間兩張小卡
        this.querySelector('.dtf-side').innerHTML = [this.clock].filter(one => one).map(() => this.range ? this.Span() : this.Clock()).join('');
        this.Ticks();

        // 觸發鈕上的字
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
    // 滑過時也走這一支；要是重建，按下與放開會落在不同的按鈕上，第二下點擊就不算數。
    Mark() {
        var same = (a, b) => !!(a && b) && a.toDateString() === b.toDateString();
        var begin = this.span.begin;
        var end = this.span.end || [this.span.hover].filter(one => one && begin && one > begin)[0] || null;

        Array.from(this.querySelectorAll('.dtf-day')).forEach(one => {
            var parts = one.dataset.at.split('-').map(Number);
            var day = new Date(parts[0], parts[1], parts[2]);
            var isBegin = this.range && same(day, begin);
            var isEnd = this.range && same(day, end);
            var picked = this.range ? (isBegin || isEnd) : same(day, this.pick.day);

            one.dataset.span = String(!!(this.range && begin && end && day > begin && day < end));
            one.removeAttribute('data-pick');
            [picked].filter(yes => yes).forEach(() => {
                one.dataset.pick = [isBegin && end && !same(begin, end) ? 'begin' : '', isEnd && !same(begin, end) ? 'end' : 'true'].filter(mark => mark)[0];
            });
        });
    }

    // 月或年檢視：一格一個
    Cells(months, kind) {
        var list = kind === 'month'
            ? months.map((one, seat) => ({ label: this.en ? one.slice(0, 3) : one, value: seat, picked: [seat === this.at.month, !!this.pick.day && this.pick.day.getFullYear() === this.at.year && this.pick.day.getMonth() === seat][Number(this.monthly)], now: seat === this.today.getMonth() && this.at.year === this.today.getFullYear() }))
            : Array.from({ length: 12 }, (_, seat) => ({ label: this.at.page + seat, value: this.at.page + seat, picked: this.at.page + seat === this.at.year, now: this.at.page + seat === this.today.getFullYear() }));

        return `<div class="dtf-cells">${list.map(one => `<button type="button" class="dtf-cell" data-kind="${kind}" data-value="${one.value}" data-pick="${one.picked}" data-today="${one.now}">${one.label}</button>`).join('')}</div>`;
    }

    // 日曆上的每一顆接上動作
    Wire() {
        Array.from(this.querySelectorAll('.dtf-day')).forEach(one => {
            var parts = one.dataset.at.split('-').map(Number);
            var day = new Date(parts[0], parts[1], parts[2]);

            one.addEventListener('click', () => this.Choose(day));
            one.addEventListener('mouseenter', () => {
                [this.range && this.span.begin && !this.span.end].filter(live => live).forEach(() => {
                    this.span.hover = day;
                    this.Mark();
                });
            });
        });

        this.Mark();

        Array.from(this.querySelectorAll('.dtf-cell')).forEach(one => one.addEventListener('click', () => {
            var moves = {
                month: () => {
                    this.at.month = Number(one.dataset.value);
                    this.view = ['day', 'month'][Number(this.monthly)];

                    // 只選月份的：點到的那個月就是選好的值，選完收起來
                    [this.monthly].filter(only => only).forEach(() => {
                        this.pick.day = new Date(this.at.year, this.at.month, 1);
                        this.Write();
                        this.Close();
                    });
                },
                year: () => { this.at.year = Number(one.dataset.value); this.view = 'month'; }
            };

            moves[one.dataset.kind]();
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

        var text = [
            [!this.span.begin, this.en ? 'Pick a start date' : '請選擇開始日期'],
            [!this.span.end, this.en ? 'Pick an end date' : '請選擇結束日期'],
            [minutes !== null && minutes <= 0, this.en ? 'End must be after start' : '結束時間需晚於開始時間'],
            [true, this.en
                ? `Total ${[Math.floor(minutes / 1440)].filter(one => one).map(one => one + 'd ').join('')}${[Math.floor((minutes % 1440) / 60)].filter(one => one).map(one => one + 'h ').join('')}${[minutes % 60].filter(one => one).map(one => one + 'm').join('')}`.trim()
                : `共 ${[Math.floor(minutes / 1440)].filter(one => one).map(one => one + ' 天 ').join('')}${[Math.floor((minutes % 1440) / 60)].filter(one => one).map(one => one + ' 小時 ').join('')}${[minutes % 60].filter(one => one).map(one => one + ' 分').join('')}`.trim()]
        ].filter(one => one[0])[0][1];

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
                [typed].filter(some => some !== '').forEach(() => { hold(key, Math.min(Number(typed), limits[key] - 1)); this.Face(); });
            });
            one.addEventListener('keydown', (event) => {
                [event.key].filter(name => name === 'Enter').forEach(() => one.blur());
                [event.key].filter(name => name === 'ArrowUp' || name === 'ArrowDown').forEach(() => {
                    event.preventDefault();
                    hold(key, (this.range ? this.span : this.pick)[key] + (event.key === 'ArrowUp' ? 1 : -1));
                    this.Paint();
                });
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
        pad = pad || ((one) => String(one).padStart(2, '0'));

        var day = (one) => this.en ? `${pad(one.getMonth() + 1)}/${pad(one.getDate())}/${one.getFullYear()}` : `${one.getFullYear()}-${pad(one.getMonth() + 1)}-${pad(one.getDate())}`;
        var month = (one) => this.en ? `${pad(one.getMonth() + 1)}/${one.getFullYear()}` : `${one.getFullYear()} 年 ${one.getMonth() + 1} 月`;
        var clock = (hour, minute) => !this.clock ? '' : (this.en ? `${pad(((hour % 12) === 0) ? 12 : hour % 12)}:${pad(minute)} ${hour < 12 ? 'AM' : 'PM'}` : `${pad(hour)}:${pad(minute)}`);

        var filled = this.range ? !!(this.span.begin && this.span.end) : !!this.pick.day;
        var empty = [
            [this.hasAttribute('empty'), this.getAttribute('empty')],
            [this.monthly, this.en ? 'Select a month' : '選擇月份'],
            [this.range && this.clock, this.en ? 'Select date range' : '選擇日期區間'],
            [this.range, this.en ? 'Select dates' : '選擇日期區間'],
            [this.clock, this.en ? 'Select date & time' : '選擇日期時間'],
            [true, this.en ? 'Select a date' : '選擇日期']
        ].filter(one => one[0])[0][1];
        var full = this.range
            ? [this.span.begin, this.span.end].filter(one => one).map(one => `${day(one)} ${clock(one === this.span.begin ? this.span.beginHour : this.span.endHour, one === this.span.begin ? this.span.beginMinute : this.span.endMinute)}`.trim()).join('  →  ')
            : [this.pick.day].filter(one => one).map(one => `${[day, month][Number(this.monthly)](one)} ${clock(this.pick.hour, this.pick.minute)}`.trim()).join('');

        return { text: filled ? full : empty, filled: filled };
    }

    // 日期加上時分，湊成一個時刻
    Moment(day, hour, minute) {
        return [day].filter(one => one).map(one => new Date(one.getFullYear(), one.getMonth(), one.getDate(), hour, minute))[0] || null;
    }

    // 寫回隱藏欄位：格式與原生 datetime-local 一樣（只選月份的與原生 month 一樣），沒選就是空的
    Write() {
        var text = (one) => [one].filter(some => some).map(some => {
            var pad = (value) => String(value).padStart(2, '0');
            var date = [`${some.getFullYear()}-${pad(some.getMonth() + 1)}-${pad(some.getDate())}`, `${some.getFullYear()}-${pad(some.getMonth() + 1)}`][Number(this.monthly)];

            return date + [this.clock].filter(has => has).map(() => `T${pad(some.getHours())}:${pad(some.getMinutes())}`).join('');
        })[0] || '';

        var moments = this.range
            ? [this.Moment(this.span.begin, this.span.beginHour, this.span.beginMinute), this.Moment(this.span.end, this.span.endHour, this.span.endMinute)]
            : [this.Moment(this.pick.day, this.pick.hour, this.pick.minute)];

        this.keeps.forEach((one, seat) => { one.value = text(moments[seat]); });
        this.dispatchEvent(new CustomEvent('change', { bubbles: true }));
    }

    // 從隱藏欄位把值讀回來（打開舊單時，欄位是先被填好的）
    Read() {
        var parse = (text) => [text].filter(one => one).map(one => new Date(one + ['', '-01T00:00'][Number(this.monthly)]))[0] || null;
        var moments = this.keeps.map(one => parse(one.value));

        [moments[0]].filter(one => one).forEach(one => {
            this.at.year = one.getFullYear();
            this.at.month = one.getMonth();
        });

        [this.range].filter(one => one).forEach(() => {
            [moments[0]].filter(one => one).forEach(one => {
                this.span.begin = new Date(one.getFullYear(), one.getMonth(), one.getDate());
                this.span.beginHour = one.getHours();
                this.span.beginMinute = one.getMinutes();
            });
            [moments[1]].filter(one => one).forEach(one => {
                this.span.end = new Date(one.getFullYear(), one.getMonth(), one.getDate());
                this.span.endHour = one.getHours();
                this.span.endMinute = one.getMinutes();
            });
        });

        [this.range].filter(one => !one).forEach(() => {
            [moments[0]].filter(one => one).forEach(one => {
                this.pick.day = new Date(one.getFullYear(), one.getMonth(), one.getDate());
                this.pick.hour = one.getHours();
                this.pick.minute = one.getMinutes();
            });
        });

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
