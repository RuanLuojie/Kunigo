// MessageField.js｜<message-field>：全站共用的打字框，打字、貼上、加檔案、送出都在一個框裡
//
// 上面打字，底下一列是按鈕：左邊「＋」和這一頁自己的按鈕，右邊圓的送出。
// 高度從一行開始跟著字變高，最多 8 行，再多就在框裡捲。
// 貼上截圖、圖片、檔案，或把檔案拖到框上：跟按「＋」選的一樣，先排在字的上面，按送出才一起送。
// 剪貼簿裡同時有字和圖時（例：從試算表複製）貼上的是字。
// Enter 送出、Shift+Enter 換行，注音還在選字時不算；用手指操作的裝置 Enter 是換行，按按鈕送出。
//
// 用法：
//   <message-field fid="pmText" label="要說的話" placeholder="例：…" files>
//       <button type="button" id="dsPoint">…</button>
//   </message-field>
//   fid 是打字那一格的 id，label 是它的名字（讀螢幕的人聽到的）；maxlength 沒給是 2000。
//   files：有這個屬性才有「＋」、才收檔案；max 是檔案合計最多幾 MB，沒給是 20。
//   send 是送出那一顆的名稱，沒給是「送出」；save：有這個屬性時那一顆的圖示是打勾。
//   disabled：不能打字、不能送出；裡面放的按鈕照常能按。
//   標籤裡面放的東西，排在「＋」的右邊。
//
// 值：element.value 是打的字，element.files 是加上去的檔案（陣列），都可讀可寫；element.empty 是兩樣都沒有。
//     element.busy 設成 true：送出中，那一顆轉圈、字和檔案先不能動；做完設回 false。
//     element.Clear() 清空字和檔案；element.Send() 跟按送出一樣；element.focus() 游標放進框裡。
// 事件：字或檔案變了發 input；按送出發 send（沒有內容、送出中、不能用時不發），要送什麼從 value、files 拿。
class MessageField extends HTMLElement {
    static observedAttributes = ['files', 'send', 'save', 'disabled', 'placeholder'];

    static icon = (paths, name) => '<svg class="mf-icon" data-icon="' + name + '" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + paths + '</svg>';

    connectedCallback() {
        if (this.box) return;
        // 頁面還在讀的時候標籤裡面的按鈕還沒讀到：等頁面讀完才畫
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => this.Draw(), { once: true });
        else this.Draw();
    }

    attributeChangedCallback() {
        if (this.box) this.Look();
    }

    Draw() {
        if (this.box) return;
        const own = [...this.childNodes];
        const { icon } = MessageField;
        this.innerHTML =
            '<ul class="mf-files" aria-label="加上去的檔案" hidden></ul>' +
            '<textarea class="mf-text" rows="1" autocomplete="off"></textarea>' +
            '<div class="mf-bar">' +
            '<button type="button" class="btn mf-btn mf-add" aria-label="加檔案" title="加檔案">' + icon('<path d="M5 12h14"></path><path d="M12 5v14"></path>', 'add') + '</button>' +
            '<input type="file" class="d-none" multiple tabindex="-1" aria-hidden="true" />' +
            '<span class="mf-own"></span>' +
            '<span class="mf-say mf-warn" role="status"></span>' +
            '<button type="button" class="btn mf-btn mf-send">' +
            icon('<path d="m5 12 7-7 7 7"></path><path d="M12 19V5"></path>', 'send') + icon('<path d="M20 6 9 17l-5-5"></path>', 'save') +
            '<span class="spinner-border spinner-border-sm" aria-hidden="true"></span></button>' +
            '</div>';
        const by = (name) => this.querySelector(name);
        this.box = by('.mf-text');
        this.list = by('.mf-files');
        this.add = by('.mf-add');
        this.picker = by('input[type="file"]');
        this.say = by('.mf-say');
        this.go = by('.mf-send');
        this.kept = [];
        this.waiting = false;
        by('.mf-own').append(...own);

        this.box.id = this.getAttribute('fid') || '';
        this.box.maxLength = Number(this.getAttribute('maxlength') || 2000);
        this.box.setAttribute('aria-label', this.getAttribute('label') || '');
        // 用手指操作的裝置：鍵盤上的 Enter 是換行
        const finger = window.matchMedia('(pointer: coarse)').matches;
        this.box.enterKeyHint = finger ? 'enter' : 'send';

        this.box.addEventListener('input', () => { this.say.textContent = ''; this.Look(); });
        this.box.addEventListener('keydown', (event) => {
            if (event.key !== 'Enter' || event.shiftKey || event.isComposing || event.keyCode === 229 || finger) return;
            event.preventDefault();
            this.Send();
        });
        this.go.addEventListener('click', () => this.Send());
        this.add.addEventListener('click', () => this.picker.click());
        this.picker.addEventListener('change', () => { this.Take([...this.picker.files]); this.picker.value = ''; });
        // 按到框裡空的地方，游標就進去
        this.addEventListener('mousedown', (event) => {
            if (event.target.closest('button, textarea, li')) return;
            event.preventDefault();
            this.focus();
        });

        // 貼上：有字就貼字，只有檔案時加檔案；截圖沒有自己的名字，給它一個
        this.box.addEventListener('paste', (event) => {
            const files = [...event.clipboardData.files];
            if (files.length === 0 || event.clipboardData.getData('text/plain') !== '') return;
            event.preventDefault();
            this.Take(files.map((file) => (file.name === 'image.png' ? new File([file], this.Name(), { type: file.type }) : file)));
        });
        // 拖檔案進來：放得進去時框變色
        const Has = (event) => [...event.dataTransfer.types].includes('Files');
        this.addEventListener('dragover', (event) => {
            if (!Has(event)) return;
            event.preventDefault();
            this.classList.toggle('mf-over', this.Open());
            event.dataTransfer.dropEffect = this.Open() ? 'copy' : 'none';
        });
        this.addEventListener('dragleave', (event) => { if (!this.contains(event.relatedTarget)) this.classList.remove('mf-over'); });
        this.addEventListener('drop', (event) => {
            if (!Has(event)) return;
            event.preventDefault();
            this.classList.remove('mf-over');
            this.Take([...event.dataTransfer.files]);
        });
        // 框變寬、變窄，或原本收著的分頁打開：字換行的地方不一樣，高度重算
        new ResizeObserver(() => this.Tall()).observe(this.box);
        this.Look();
    }

    // 收不收檔案
    Open() {
        return this.hasAttribute('files') && !this.hasAttribute('disabled') && !this.waiting;
    }

    // 貼上的截圖叫「貼上的圖片 1.png」，一張一個號碼
    Name() {
        const used = this.kept.map((file) => file.name);
        let no = 1;
        while (used.includes('貼上的圖片 ' + no + '.png')) no += 1;
        return '貼上的圖片 ' + no + '.png';
    }

    // 加檔案：合計超過上限的那一個不加，寫出來
    Take(files) {
        if (files.length === 0) return;
        if (!this.hasAttribute('files')) { this.say.textContent = '這裡只能貼文字'; return; }
        if (!this.Open()) return;
        const max = Number(this.getAttribute('max') || 20);
        const left = files.filter((file) => {
            const fits = [...this.kept, file].reduce((sum, one) => sum + one.size, 0) <= max * 1048576;
            if (fits) this.kept = [...this.kept, file];
            return !fits;
        });
        this.Files();
        this.focus();
        this.box.dispatchEvent(new Event('input', { bubbles: true }));
        this.say.textContent = left.length > 0 ? '檔案合計最多 ' + max + 'MB' : '';
    }

    // 畫加上去的檔案：圖片是縮圖，其他是檔案的圖示；檔名、大小、拿掉
    Files() {
        this.list.querySelectorAll('img').forEach((one) => URL.revokeObjectURL(one.src));
        this.list.hidden = this.kept.length === 0;
        this.list.replaceChildren(...this.kept.map((file) => {
            const one = document.createElement('li');
            one.className = 'mf-file';
            one.innerHTML = '<span class="mf-shot">' + MessageField.icon('<path d="M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z"></path><path d="M14 2v4a2 2 0 0 0 2 2h4"></path>', 'file') + '</span>' +
                '<span class="mf-what"><span class="mf-name"></span><span class="mf-size"></span></span>' +
                '<button type="button" class="btn mf-drop" aria-label="拿掉" title="拿掉">' + MessageField.icon('<path d="M18 6 6 18"></path><path d="m6 6 12 12"></path>', 'drop') + '</button>';
            const name = one.querySelector('.mf-name');
            name.textContent = file.name;
            name.title = file.name;
            one.querySelector('.mf-size').textContent = file.size < 1048576 ? Math.max(1, Math.round(file.size / 1024)) + ' KB' : (file.size / 1048576).toFixed(1) + ' MB';
            if (file.type.startsWith('image/')) {
                const shot = new Image();
                shot.alt = '';
                // 瀏覽器畫不出來的圖片種類：留著檔案的圖示
                shot.onload = () => one.querySelector('.mf-shot').replaceChildren(shot);
                shot.src = URL.createObjectURL(file);
            }
            one.querySelector('button').addEventListener('click', () => {
                this.files = this.kept.filter((two) => two !== file);
                this.focus();
                this.box.dispatchEvent(new Event('input', { bubbles: true }));
            });
            return one;
        }));
        this.Look();
    }

    // 照現在的內容和屬性：哪幾顆能按、送出那一顆的名稱和圖示、高度
    Look() {
        const off = this.hasAttribute('disabled');
        const name = this.getAttribute('send') || '送出';
        this.box.placeholder = this.getAttribute('placeholder') || '';
        this.box.disabled = off;
        this.box.readOnly = this.waiting;
        this.add.hidden = !this.hasAttribute('files');
        this.add.disabled = !this.Open();
        this.list.querySelectorAll('button').forEach((one) => { one.disabled = this.waiting; });
        this.go.disabled = off || (this.empty && !this.waiting);
        this.go.setAttribute('aria-label', this.waiting ? name + '中' : name);
        this.go.title = name;
        this.go.setAttribute('aria-busy', String(this.waiting));
        this.Tall();
    }

    Tall() {
        this.box.style.height = 'auto';
        this.box.style.height = this.box.scrollHeight + 'px';
        // 超過最高的行數才捲
        this.box.style.overflowY = this.box.scrollHeight > this.box.clientHeight + 1 ? 'auto' : 'hidden';
    }

    get value() { return this.box ? this.box.value : ''; }
    set value(words) { this.box.value = words; this.Look(); }

    get files() { return [...this.kept]; }
    set files(files) { this.kept = [...files]; this.Files(); }

    get empty() { return this.box.value.trim() === '' && this.kept.length === 0; }

    get busy() { return this.waiting; }
    set busy(on) { this.waiting = on; this.Look(); }

    Clear() {
        this.say.textContent = '';
        this.value = '';
        this.files = [];
    }

    Send() {
        if (this.go.disabled || this.waiting) return;
        this.dispatchEvent(new CustomEvent('send'));
    }

    focus(options) {
        this.box.focus(options);
    }
}

customElements.define('message-field', MessageField);
