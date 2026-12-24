// ColorField.js｜<color-field>：全站共用的選顏色欄位，左邊一塊顏色按了用選的，右邊打 # 加 6 碼
class ColorField extends HTMLElement {
    // 放進畫面：畫出一塊顏色和打字的格子，兩邊跟著換
    connectedCallback() {
        if (this.text) return;
        const label = this.getAttribute('label') || '';
        this.innerHTML = '<input type="color" class="form-control clf-pick" /><input type="text" class="form-control font-monospace clf-text" maxlength="7" autocomplete="off" spellcheck="false" />';
        [this.pick, this.text] = this.children;
        this.pick.setAttribute('aria-label', '選' + label);
        this.text.setAttribute('aria-label', label);
        this.text.id = this.getAttribute('fid') || '';
        this.text.name = this.getAttribute('name') || '';
        this.value = this.getAttribute('value') || '#000000';
        this.text.defaultValue = this.text.value;
        this.pick.defaultValue = this.pick.value;

        this.pick.addEventListener('input', () => { this.text.value = this.pick.value; });
        this.text.addEventListener('input', (event) => {
            const typed = ColorField.Hex(this.text.value);
            if (typed) this.pick.value = typed;
            else event.stopPropagation();
        });
        this.text.addEventListener('change', () => { this.value = this.pick.value; });
    }

    // 顏色碼：# 加 3 碼或 6 碼換成小寫的 6 碼，其他的是空字串
    static Hex(text) {
        const code = text.trim().toLowerCase().replace(/^#?/, '#');
        return /^#[0-9a-f]{6}$/.test(code) ? code : /^#[0-9a-f]{3}$/.test(code) ? code.replace(/[0-9a-f]/g, '$&$&') : '';
    }

    get value() {
        return this.pick.value;
    }

    set value(text) {
        this.pick.value = ColorField.Hex(text) || this.pick.value;
        this.text.value = this.pick.value;
    }
}

customElements.define('color-field', ColorField);
