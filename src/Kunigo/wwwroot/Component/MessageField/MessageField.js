// MessageField.js｜<message-field>：全站共用的打字框，打字、貼上、加檔案、送出都在一個框裡
class MessageField extends HTMLElement {
    static observedAttributes = ['files', 'send', 'save', 'sending', 'disabled', 'placeholder'];

    static icon = (paths, name) => '<svg class="mf-icon" data-icon="' + name + '" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + paths + '</svg>';

    // 放進畫面：畫出打字框
    connectedCallback() {
        if (this.box) return;
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => this.Draw(), { once: true });
        else this.Draw();
    }

    // 屬性變了：照新的屬性重算按鈕和樣子
    attributeChangedCallback() {
        if (this.box) this.Look();
    }

    // 畫：把加上去的檔案、打字框和底下的按鈕放進來
    Draw() {
        if (this.box) return;
        const own = [...this.childNodes];
        const { icon } = MessageField;
        this.innerHTML =
            '<ul class="mf-files" aria-label="已附加檔案" hidden></ul>' +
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
        this.addEventListener('mousedown', (event) => {
            if (event.target.closest('button, textarea, li')) return;
            event.preventDefault();
            this.focus();
        });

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
        new ResizeObserver(() => this.Tall()).observe(this.box);
        this.Look();
    }

    // 收檔案：這個框收不收檔案
    Open() {
        return this.hasAttribute('files') && !this.hasAttribute('disabled') && !this.waiting;
    }

    // 貼上的圖名：貼上的截圖叫「貼上的圖片 1.png」，一張一個號碼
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
        const busy = this.waiting || this.hasAttribute('sending');
        this.box.placeholder = this.getAttribute('placeholder') || '';
        this.box.disabled = off;
        this.box.readOnly = this.waiting;
        this.add.hidden = !this.hasAttribute('files');
        this.add.disabled = !this.Open();
        this.list.querySelectorAll('button').forEach((one) => { one.disabled = this.waiting; });
        this.go.disabled = off || (this.empty && !this.waiting);
        this.go.setAttribute('aria-label', busy ? name + '中' : name);
        this.go.title = name;
        this.go.setAttribute('aria-busy', String(busy));
        this.Tall();
    }

    // 高度：打字框跟著字長高，超過最高時捲動
    Tall() {
        this.box.style.height = 'auto';
        this.box.style.height = this.box.scrollHeight + 'px';
        this.box.style.overflowY = this.box.scrollHeight > this.box.clientHeight + 1 ? 'auto' : 'hidden';
    }

    // 內容：打的字
    get value() { return this.box ? this.box.value : ''; }
    set value(words) { this.box.value = words; this.Look(); }

    // 檔案：加上去的檔案
    get files() { return [...this.kept]; }
    set files(files) { this.kept = [...files]; this.Files(); }

    // 空的：沒打字也沒檔案
    get empty() { return this.box.value.trim() === '' && this.kept.length === 0; }

    // 送出中：等站台回時不能再送
    get busy() { return this.waiting; }
    set busy(on) { this.waiting = on; this.Look(); }

    // 清空：字、檔案、原因都清掉
    Clear() {
        this.say.textContent = '';
        this.value = '';
        this.files = [];
    }

    // 送出：能送時發 send
    Send() {
        if (this.go.disabled || this.waiting) return;
        this.dispatchEvent(new CustomEvent('send'));
    }

    // 焦點：焦點放進打字框
    focus(options) {
        this.box.focus(options);
    }
}

customElements.define('message-field', MessageField);
