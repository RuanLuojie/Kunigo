// RichField.js｜<rich-field>：全站共用的有格式的編輯框（例：寫信的內文、簽名）；<rich-view>：照格式顯示一段 html（例：看信、原信）
//
// <rich-field>
// 框上面一列工具：粗體、斜體、底線｜字的大小、字的顏色｜項目符號、編號｜連結、圖片｜清除格式；一列放不下就往右捲。
// 選一段字再按就套到那段字，沒選字時套到接著打的字；Ctrl+B、Ctrl+I、Ctrl+U 也可以；游標所在的字是粗體、斜體、底線、清單、連結時那一顆亮著。
// 工具列是一個 tab 停點：← → 在工具之間移動，Home、End 到頭尾；字的大小、顏色是選單，↑ ↓ 移動、Enter 選、Esc 收起。
// 字的大小三種：小、一般、大；顏色七種：黑、灰、紅、橘、綠、藍、紫，值取站台的代幣。
// 連結：按「連結」工具列下面一行打網址（http、https、mailto 開頭；www. 開頭的自動補 https://），Enter 或「套用」套上，Esc 收起；
//       游標在連結上時那一行帶著現在的網址，可以改，也可以「移除連結」；沒選字時插入一段寫著網址的連結。
// 圖片：按「圖片」選一個圖檔（PNG、JPG、GIF），或直接貼上、拖進框裡；比 960px 寬的 PNG、JPG 先縮成 960px 寬；一張最多 1MB，縮好還超過寫「圖片一張最多 1MB」，不插入；
//       插在游標的位置，寬度最多跟框一樣寬；點一張圖，工具列下面一行是「小」「中」「大」「原始大小」、「單獨一行」「字在右邊」和「移除圖片」；
//       字在右邊：圖靠左（align="left"，信箱都認得），後面的字排在圖的右邊。
// 貼上、拖進來的字只留粗體、斜體、底線、字的大小和顏色、連結、清單、圖片，其他樣式拿掉；剪貼簿裡同時有字和圖時貼上的是字；
//       裡面的圖從它的網址拿來放進框裡，拿不到的不貼，寫「有 N 張圖片拿不到，請另存成檔案，再按「圖片」插入」。
//
// 用法：
//   <rich-field name="body" fid="wm-body" label="內文" value="<div>…</div>"></rich-field>
//   fid 是打字那一格的 id（<label for> 對它，點標籤游標進框裡）；label 是它的名字（讀螢幕的人聽到的）。
//   value 是一開始的內容（html）；placeholder 是框裡沒有字時淡淡寫的字；describedby 是說明的 id，接在框的 aria-describedby。
//   maxlength：最多幾個字（看得到的字，換行、圖片不算），框下面寫「已打 / 最多」，超過時變紅、寫「最多 N 個字」。
//   plain：沒有外框（例：寫信的內文，和上面的欄位一樣只有線）。
//
// 值：跟著送出的是藏起來的 input（name 照標記上的），值是整理過的 html：只留上面那幾種格式，圖片是 data: 網址；沒有字也沒有圖時是空字串。
//     element.value 可讀可寫，內容變了發 input；element.name 是標記上的 name，element.form 是所在的表單。
//     RichField.Clean(html) 把一段 html 整理成只留那幾種格式（貼上、讀進來時都用它）。
//
// <rich-view>
// 把 html 放進一個不能跑程式的 iframe 裡顯示：信裡的程式不跑、表單不能送，點連結在新分頁打開；高度跟著內容，字照站台的樣子。
// 用法：<rich-view html="<div>…</div>" label="內文"></rich-view>；html 是空的時候什麼都不畫。
class RichField extends HTMLElement {
    // 字的大小：編輯時是 <font size>（瀏覽器的格式指令會把外層的大小拆開，不會一層包一層），存出去換成 span 的 font-size（跟外層比的倍數）
    static sizes = [
        { name: 'small', label: '小', font: '2', scale: .8 },
        { name: 'normal', label: '一般', font: '3', scale: 1 },
        { name: 'large', label: '大', font: '5', scale: 1.25 },
    ];

    // 字的顏色：值取站台的代幣，畫的時候換成 #rrggbb（信裡要寫實際的顏色）
    static colors = [
        { label: '黑', token: '--fg' },
        { label: '灰', token: '--fg-muted' },
        { label: '紅', token: '--danger' },
        { label: '橘', token: '--pen-orange' },
        { label: '綠', token: '--ok' },
        { label: '藍', token: '--accent' },
        { label: '紫', token: '--bs-purple' },
    ];

    // 點一張圖時的寬度：寬度 0 是原始大小
    static widths = [
        { label: '小', width: 160 },
        { label: '中', width: 320 },
        { label: '大', width: 480 },
        { label: '原始大小', width: 0 },
    ];

    // 圖片：一張最多 1MB，只收 PNG、JPG、GIF；比 widest 寬的 PNG、JPG 先縮成這麼寬
    static most = 1024 * 1024;
    static widest = 960;
    static kinds = ['image/png', 'image/jpeg', 'image/gif'];

    // 整理 html 時：整段拿掉的標籤、換成 div 的區塊、原樣留下的標籤
    static drop = new Set(['script', 'style', 'head', 'title', 'meta', 'link', 'base', 'template', 'iframe', 'frame', 'frameset', 'object', 'embed', 'applet',
        'noscript', 'svg', 'math', 'select', 'option', 'optgroup', 'datalist', 'textarea', 'input', 'button', 'canvas', 'video', 'audio', 'source', 'track',
        'map', 'area', 'param', 'hr', 'xml', 'colgroup', 'col']);
    static blocks = new Set(['address', 'article', 'aside', 'blockquote', 'center', 'dd', 'details', 'dl', 'dt', 'fieldset', 'figcaption', 'figure', 'footer',
        'form', 'header', 'main', 'nav', 'pre', 'section', 'summary', 'table', 'tbody', 'thead', 'tfoot', 'tr', 'caption', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6']);
    static kept = new Set(['p', 'div', 'ul', 'ol', 'li']);

    // 一個 lucide 圖示
    static Icon(name, more) {
        const svg = window.lucide.createElement(window.lucide[name]);
        svg.setAttribute('aria-hidden', 'true');
        svg.setAttribute('class', 'rf-icon ' + (more || ''));
        return svg.outerHTML;
    }

    // 一個顏色換成 #rrggbb；不是顏色、透明的是空字串
    static Hex(value) {
        const text = String(value || '').trim();
        if (text === '' || /^(inherit|initial|unset|revert|currentcolor|transparent)/i.test(text)) return '';
        RichField.pen = RichField.pen || document.createElement('canvas').getContext('2d');
        RichField.pen.fillStyle = '#010203';
        RichField.pen.fillStyle = text;
        const got = RichField.pen.fillStyle;
        if (!got.startsWith('#')) return '';
        return got === '#010203' && text.toLowerCase() !== '#010203' ? '' : got;
    }

    // 樣式寫的字的大小換成三種之一；沒寫是空字串（跟外層一樣）
    static Size(css, attr, tag) {
        if (/^h[1-3]$/.test(tag)) return 'large';
        if (attr) return /^[+-]/.test(attr) ? '' : ['', 'small', 'small', 'normal', 'normal', 'large', 'large', 'large'][Number(attr)] || '';
        const text = String(css || '').trim().toLowerCase();
        if (text === '') return '';
        if (/^(xx-small|x-small|small|smaller)$/.test(text)) return 'small';
        if (text === 'medium') return 'normal';
        if (/^(large|x-large|xx-large|xxx-large|larger)$/.test(text)) return 'large';
        const number = parseFloat(text);
        if (!(number > 0)) return '';
        // 跟外層比的（em、%）照倍數分；實際大小（px、pt）照一般內文 13.75px 左右分
        const scale = /r?em$/.test(text) ? number : /%$/.test(text) ? number / 100 : 0;
        const px = /px$/.test(text) ? number : /pt$/.test(text) ? number * 4 / 3 : 0;
        if (scale) return scale <= .9 ? 'small' : scale >= 1.15 ? 'large' : 'normal';
        if (px) return px <= 12 ? 'small' : px >= 17 ? 'large' : 'normal';
        return '';
    }

    // 一個標籤帶的格式：顏色、大小、粗體、斜體、底線
    static Look(node, tag) {
        const style = node.style || {};
        const weight = String(style.fontWeight || '');
        const slant = String(style.fontStyle || '');
        const line = String(style.textDecorationLine || style.textDecoration || '');
        return {
            color: RichField.Hex(style.color || (tag === 'font' ? node.getAttribute('color') : '')),
            size: RichField.Size(style.fontSize, tag === 'font' ? node.getAttribute('size') : '', tag),
            bold: (['b', 'strong', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6'].includes(tag) && !/^(normal|lighter|[1-5]00)$/.test(weight)) || /^(bold|bolder|[6-9]00)$/.test(weight),
            italic: (['i', 'em'].includes(tag) && slant !== 'normal') || /^(italic|oblique)/.test(slant),
            underline: (tag === 'u' && !/none/.test(line)) || /underline/.test(line),
        };
    }

    // 格式換成一層一層的標籤（外到內）：顏色和大小一層（編輯時 font、存出去 span），再來粗體、斜體、底線
    static Chain(look, size, doc, edit) {
        const chain = [];
        const step = RichField.sizes.find((one) => one.name === look.size);
        const sized = step && look.size !== size;
        if (look.color || sized) {
            const one = doc.createElement(edit ? 'font' : 'span');
            if (edit) {
                if (look.color) one.setAttribute('color', look.color);
                if (sized) one.setAttribute('size', step.font);
            }
            else {
                const scale = sized ? Math.round(step.scale / RichField.sizes.find((each) => each.name === size).scale * 1000) / 1000 : 0;
                one.setAttribute('style', [look.color && 'color: ' + look.color, scale && 'font-size: ' + scale + 'em'].filter(Boolean).join('; '));
            }
            chain.push(one);
        }
        if (look.bold) chain.push(doc.createElement('b'));
        if (look.italic) chain.push(doc.createElement('i'));
        if (look.underline) chain.push(doc.createElement('u'));
        return chain;
    }

    // 連結：只留 http、https、mailto 的，在新分頁打開；其他的拿掉連結、留字
    static Anchor(node, doc) {
        const href = String(node.getAttribute('href') || '').trim();
        if (!/^(https?:\/\/|mailto:)\S/i.test(href)) return null;
        const one = doc.createElement('a');
        one.setAttribute('href', href);
        one.setAttribute('target', '_blank');
        one.setAttribute('rel', 'noopener');
        return one;
    }

    // 圖片：只留 data:（PNG、JPG、GIF，最多 1MB）和 cid: 的，帶替代文字、寬度
    static Image(node, doc) {
        const src = String(node.getAttribute('src') || '').trim();
        const ok = /^data:image\/(png|jpeg|gif);base64,[a-z0-9+/=\s]+$/i.test(src) || /^cid:[^\s"'<>]+$/i.test(src);
        if (!ok) return null;
        if (src.startsWith('data:') && (src.length - src.indexOf(',')) * 3 / 4 > RichField.most) {
            RichField.big = true;
            return null;
        }
        const one = doc.createElement('img');
        one.setAttribute('src', src);
        const alt = node.getAttribute('alt');
        if (alt) one.setAttribute('alt', alt);
        const width = parseInt(node.getAttribute('width') || (/px$/.test(node.style ? node.style.width : '') ? node.style.width : ''), 10);
        if (width > 0) one.setAttribute('width', String(width));
        const left = String(node.getAttribute('align') || '').toLowerCase() === 'left' || (node.style && node.style.float === 'left');
        RichField.Side(one, left ? 'left' : '');
        return one;
    }

    // 一層一層抄過去：只抄留得下的標籤和格式，空白照網頁的規則併成一個
    static Copy(from, into, doc, edit, size) {
        from.childNodes.forEach((node) => {
            if (node.nodeType === 3) {
                if (!/^\s*$/.test(node.data) || !/\n/.test(node.data)) into.append(doc.createTextNode(node.data.replace(/[\t\n\r\f ]+/g, ' ')));
                return;
            }
            if (node.nodeType !== 1) return;
            const tag = node.localName;
            if (RichField.drop.has(tag) || tag.includes(':')) return;
            if (tag === 'img') {
                const image = RichField.Image(node, doc);
                if (image) into.append(image);
                return;
            }
            if (tag === 'br') {
                into.append(doc.createElement('br'));
                return;
            }
            const look = RichField.Look(node, tag);
            const box = RichField.kept.has(tag) ? doc.createElement(tag) : tag === 'a' ? RichField.Anchor(node, doc) : RichField.blocks.has(tag) ? doc.createElement('div') : null;
            const parts = [box, ...RichField.Chain(look, size, doc, edit)].filter(Boolean);
            parts.reduce((outer, inner) => { outer.append(inner); return inner; }, into);
            RichField.Copy(node, parts.length ? parts[parts.length - 1] : into, doc, edit, look.size || size);
            if (tag === 'td' || tag === 'th') into.append(doc.createTextNode(' '));
        });
    }

    // 整理一段 html：只留粗體、斜體、底線、字的大小和顏色、連結、清單、圖片、段落和換行；edit 是放進編輯框的樣子（大小、顏色用 font）
    static Clean(html, edit) {
        const doc = new DOMParser().parseFromString(String(html || ''), 'text/html');
        const into = doc.createElement('div');
        RichField.Copy(doc.body, into, doc, Boolean(edit), 'normal');
        return into.innerHTML;
    }

    connectedCallback() {
        if (!this.edit) this.Draw();

        // 游標移動時記住位置（按工具時放回去），工具的亮暗跟著游標所在的字
        this.moved = this.moved || (() => this.Moved());
        // 點到、焦點移到選單外面就收起選單；畫面捲動、改大小時選單跟著按鈕走
        this.away = this.away || ((event) => [this.open].filter((menu) => menu && !menu.contains(event.target) && !this.Button(menu).contains(event.target)).forEach(() => this.Shut(false)));
        this.follow = this.follow || (() => [this.open].filter(Boolean).forEach((menu) => this.Place(menu)));
        // 點對著這一格的標籤：游標進框裡
        this.named = this.named || ((event) => [event.target.closest('label[for="' + this.edit.id + '"]')].filter(Boolean).forEach(() => this.edit.focus()));
        document.addEventListener('selectionchange', this.moved);
        document.addEventListener('mousedown', this.away);
        document.addEventListener('focusin', this.away);
        document.addEventListener('scroll', this.follow, true);
        document.addEventListener('click', this.named);
        window.addEventListener('resize', this.follow);
    }

    disconnectedCallback() {
        this.Shut(false);
        document.removeEventListener('selectionchange', this.moved);
        document.removeEventListener('mousedown', this.away);
        document.removeEventListener('focusin', this.away);
        document.removeEventListener('scroll', this.follow, true);
        document.removeEventListener('click', this.named);
        window.removeEventListener('resize', this.follow);
    }

    // 畫：工具列、連結那一行、圖片那一行、編輯框、框下面那一行（原因、字數）、藏起來的 input、選檔、兩張選單
    Draw() {
        const Icon = RichField.Icon;
        const id = this.getAttribute('fid') || 'rf' + Math.random().toString(36).slice(2);
        const label = this.getAttribute('label') || '內文';
        const Tool = (act, icon, name, more) => '<button type="button" class="btn square-control-md rf-tool" data-act="' + act + '" aria-label="' + name + '" title="' + name + '" data-bs-toggle="tooltip" tabindex="-1"' + (more || '') + '>' + Icon(icon) + '</button>';
        const Key = (name, key) => ' aria-pressed="false" aria-keyshortcuts="Control+' + key + '" data-bs-title="' + name + '（Ctrl ' + key + '）"';
        const gap = '<span class="rf-gap" aria-hidden="true"></span>';
        this.most = Number(this.getAttribute('maxlength')) || 0;

        // 顏色照代幣算成實際的值
        const root = getComputedStyle(document.documentElement);
        this.colors = RichField.colors.map((one) => ({ label: one.label, hex: RichField.Hex(root.getPropertyValue(one.token)) || '#000000' }));

        this.innerHTML = `
            <div class="rf">
                <div class="rf-bar" role="toolbar" aria-label="${label}的格式" aria-controls="${id}">
                    ${Tool('bold', 'Bold', '粗體', Key('粗體', 'B'))}
                    ${Tool('italic', 'Italic', '斜體', Key('斜體', 'I'))}
                    ${Tool('underline', 'Underline', '底線', Key('底線', 'U'))}
                    ${gap}
                    ${Tool('size', 'ALargeSmall', '字的大小', ' aria-haspopup="menu" aria-expanded="false"')}
                    ${Tool('color', 'Baseline', '字的顏色', ' aria-haspopup="menu" aria-expanded="false"')}
                    ${gap}
                    ${Tool('insertUnorderedList', 'List', '項目符號', ' aria-pressed="false"')}
                    ${Tool('insertOrderedList', 'ListOrdered', '編號', ' aria-pressed="false"')}
                    ${gap}
                    ${Tool('link', 'Link', '連結', ' aria-pressed="false" aria-expanded="false"')}
                    ${Tool('image', 'ImagePlus', '圖片')}
                    ${gap}
                    ${Tool('removeFormat', 'RemoveFormatting', '清除格式')}
                </div>
                <div class="rf-row" data-row="link" hidden>
                    <input type="text" class="form-control form-control-sm rf-url" inputmode="url" autocomplete="off" spellcheck="false" maxlength="2000" placeholder="https://" aria-label="網址" />
                    <button type="button" class="btn btn-outline-secondary btn-sm text-nowrap" data-act="link-apply">套用</button>
                    <button type="button" class="btn btn-outline-secondary btn-sm text-nowrap" data-act="link-drop" hidden>移除連結</button>
                    <button type="button" class="btn square-control-md rf-tool" data-act="link-shut" aria-label="收起" title="收起" data-bs-toggle="tooltip">${Icon('X')}</button>
                </div>
                <div class="rf-row" data-row="image" hidden>
                    <div class="btn-group btn-group-sm" role="group" aria-label="圖片大小">
                        ${RichField.widths.map((one) => '<button type="button" class="btn btn-outline-secondary text-nowrap" data-act="width" data-width="' + one.width + '" aria-pressed="false">' + one.label + '</button>').join('')}
                    </div>
                    <div class="btn-group btn-group-sm" role="group" aria-label="圖片和字怎麼排">
                        <button type="button" class="btn btn-outline-secondary text-nowrap" data-act="align" data-align="" aria-pressed="false">單獨一行</button>
                        <button type="button" class="btn btn-outline-secondary text-nowrap" data-act="align" data-align="left" aria-pressed="false">字在右邊</button>
                    </div>
                    <button type="button" class="btn btn-outline-danger btn-sm text-nowrap" data-act="image-drop">移除圖片</button>
                </div>
                <div class="rf-edit" id="${id}" contenteditable="true" role="textbox" aria-multiline="true" aria-label="${label}" spellcheck="true"></div>
                <div class="rf-foot">
                    <span class="rf-says" hidden>${Icon('TriangleAlert', 'sp-warn')}<span class="rf-says-text"></span></span>
                    <span class="rf-count" hidden></span>
                    <span class="visually-hidden" role="status"></span>
                </div>
                <input type="hidden" />
                <input type="file" class="d-none" accept="${RichField.kinds.join(',')}" tabindex="-1" aria-hidden="true" />
            </div>
            <div class="dropdown-menu rf-menu" popover="manual" role="menu" data-menu="size" aria-label="字的大小">
                ${RichField.sizes.map((one) => '<button type="button" class="dropdown-item" role="menuitemradio" aria-checked="false" tabindex="-1" data-size="' + one.name + '">' + Icon('Check', 'rf-check') + '<span class="rf-size-' + one.name + '">' + one.label + '</span></button>').join('')}
            </div>
            <div class="dropdown-menu rf-menu" popover="manual" role="menu" data-menu="color" aria-label="字的顏色">
                ${this.colors.map((one) => '<button type="button" class="dropdown-item" role="menuitemradio" aria-checked="false" tabindex="-1" data-color="' + one.hex + '">' + Icon('Check', 'rf-check') + '<span class="rf-swatch" style="background:' + one.hex + '"></span><span>' + one.label + '</span></button>').join('')}
            </div>`;

        this.box = this.querySelector('.rf');
        this.bar = this.querySelector('.rf-bar');
        this.edit = this.querySelector('.rf-edit');
        this.url = this.querySelector('.rf-url');
        this.kept = this.querySelector('input[type="hidden"]');
        this.pick = this.querySelector('input[type="file"]');
        this.kept.name = this.getAttribute('name') || '';
        this.tools = [...this.bar.querySelectorAll('.rf-tool')];
        this.tools[0].tabIndex = 0;
        [this.getAttribute('placeholder')].filter(Boolean).forEach((text) => { this.edit.dataset.placeholder = text; });
        [this.getAttribute('describedby')].filter(Boolean).forEach((ids) => this.edit.setAttribute('aria-describedby', ids));

        // 一開始的內容；value 屬性讀完就拿掉（圖片的 data: 網址很長，不留兩份）
        this.Put(this.getAttribute('value') || '');
        this.removeAttribute('value');

        // 打字的段落用 div（跟寄出去的信一樣）；粗體、顏色這些寫成標籤，不寫成樣式
        this.edit.addEventListener('focus', () => {
            document.execCommand('defaultParagraphSeparator', false, 'div');
            document.execCommand('styleWithCSS', false, false);
        });

        // 按工具不把游標從框裡拿走：滑鼠按下時不搶焦點（打網址那一格除外）
        this.box.addEventListener('mousedown', (event) => [event.target.closest('button')].filter(Boolean).forEach(() => event.preventDefault()));
        this.querySelectorAll('.rf-menu').forEach((menu) => menu.addEventListener('mousedown', (event) => event.preventDefault()));

        this.box.addEventListener('click', (event) => [event.target.closest('button[data-act]')].filter(Boolean).forEach((one) => this.Act(one)));
        this.querySelectorAll('.rf-menu').forEach((menu) => {
            menu.addEventListener('click', (event) => [event.target.closest('.dropdown-item')].filter(Boolean).forEach((one) => this.Choose(menu, one)));
            menu.addEventListener('keydown', (event) => this.MenuKey(menu, event));
        });
        this.bar.addEventListener('keydown', (event) => this.BarKey(event));

        // 打字、格式指令改了內容：藏起來的值跟著換、發 input；原因收起來
        this.edit.addEventListener('input', (event) => {
            event.stopPropagation();
            this.Say('');
            this.Changed();
        });
        this.edit.addEventListener('keydown', (event) => this.EditKey(event));
        this.edit.addEventListener('click', (event) => {
            if (event.target.localName === 'img') this.Pick(event.target);
        });
        this.edit.addEventListener('paste', (event) => this.Paste(event));
        this.edit.addEventListener('dragstart', () => { this.dragging = true; });
        this.edit.addEventListener('dragend', () => { this.dragging = false; });
        this.edit.addEventListener('dragover', (event) => { if (!this.dragging) event.preventDefault(); });
        this.edit.addEventListener('drop', (event) => this.Drop(event));

        // 打網址那一格：Enter 套用、Esc 收起
        this.url.addEventListener('keydown', (event) => {
            if (event.key === 'Enter') { event.preventDefault(); this.Link(); }
            if (event.key === 'Escape') { event.preventDefault(); event.stopPropagation(); this.Row(''); this.Back(); }
        });
        this.url.addEventListener('input', () => this.Say(''));

        this.pick.addEventListener('change', () => {
            const files = [...this.pick.files];
            this.pick.value = '';
            this.Images(files);
        });
    }

    get name() {
        return this.getAttribute('name') || '';
    }

    get form() {
        return this.closest('form');
    }

    get value() {
        return this.kept ? this.kept.value : '';
    }

    set value(html) {
        if (!this.edit) this.Draw();
        this.Put(html);
    }

    focus(options) {
        if (this.edit) this.edit.focus(options);
    }

    // 換掉整個內容：整理過才放進框裡；空的放一個空段落，打的第一行也是段落
    Put(html) {
        RichField.big = false;
        const clean = RichField.Clean(html, true);
        this.edit.innerHTML = clean.trim() === '' ? '<div><br></div>' : clean;
        this.chosen = null;
        this.range = null;
        this.Row('');
        this.Sync();
    }

    // 存出去的值：沒有字也沒有圖是空字串
    Out() {
        const blank = this.edit.textContent.trim() === '' && !this.edit.querySelector('img');
        return blank ? '' : RichField.Clean(this.edit.innerHTML, false);
    }

    // 藏起來的值、字數、框裡淡淡的提示字跟著內容
    Sync() {
        this.kept.value = this.Out();
        this.edit.classList.toggle('rf-blank', this.kept.value === '');
        this.Count();
    }

    // 內容變了：跟著換，發 input（表單照它存草稿、收起原因）
    Changed() {
        this.Sync();
        this.Moved();
        this.dispatchEvent(new Event('input', { bubbles: true }));
    }

    // 字數：看得到的字，換行、圖片不算；有最多幾個字時才寫，超過變紅
    Count() {
        const count = this.querySelector('.rf-count');
        if (!this.most) return;
        const used = [...this.edit.innerText.replace(/\n/g, '')].length;
        const over = used > this.most;
        count.hidden = false;
        count.textContent = used.toLocaleString() + ' / ' + this.most.toLocaleString();
        count.classList.toggle('rf-over', over);
        this.edit.setAttribute('aria-invalid', String(over));
        const text = '最多 ' + this.most.toLocaleString() + ' 個字';
        if (over) this.Say(text);
        else if (this.querySelector('.rf-says-text').textContent === text) this.Say('');
    }

    // 框下面那一行：寫原因（紅字、前面一個警示圖示），空字串是收起來
    Say(text) {
        const says = this.querySelector('.rf-says');
        if (!says) return;
        this.querySelector('.rf-says-text').textContent = text;
        says.hidden = text === '';
        if (text !== '') this.querySelector('.rf-foot [role="status"]').textContent = text;
    }

    // 游標移動：在框裡就記住位置；選的圖不在選取範圍裡就取消；工具亮暗、選單打勾跟著游標所在的字
    Moved() {
        const selection = document.getSelection();
        if (!selection || selection.rangeCount === 0 || !this.edit.contains(selection.anchorNode)) return;
        const range = selection.getRangeAt(0);
        this.range = range.cloneRange();
        if (this.chosen && (range.collapsed || !range.intersectsNode(this.chosen))) this.Pick(null);

        const node = selection.anchorNode.nodeType === 1 ? selection.anchorNode : selection.anchorNode.parentElement;
        const Near = (selector) => {
            const one = node.closest(selector);
            return one && this.edit.contains(one) ? one : null;
        };
        ['bold', 'italic', 'underline', 'insertUnorderedList', 'insertOrderedList'].forEach((act) => {
            this.Tool(act).setAttribute('aria-pressed', String(document.queryCommandState(act)));
        });
        this.Tool('link').setAttribute('aria-pressed', String(Boolean(Near('a'))));

        const size = Near('font[size]');
        this.now = {
            size: (RichField.sizes.find((one) => size && one.font === size.getAttribute('size')) || RichField.sizes[1]).name,
            color: RichField.Hex(Near('font[color]') ? Near('font[color]').getAttribute('color') : '') || this.colors[0].hex,
        };
        this.Tool('color').style.setProperty('--rf-now', this.now.color);
    }

    // 工具列上的一顆工具
    Tool(act) {
        return this.bar.querySelector('[data-act="' + act + '"]');
    }

    // 選單的那一顆按鈕
    Button(menu) {
        return this.Tool(menu.dataset.menu);
    }

    // 焦點和游標放回框裡剛才的位置：焦點不在框裡（例：用鍵盤按工具、選單、打網址）時，或 force（例：拖進來的位置、要刪的圖）
    Back(force) {
        const away = document.activeElement !== this.edit;
        if (away) this.edit.focus({ preventScroll: true });
        if (!this.range || (!away && !force)) return;
        const selection = document.getSelection();
        selection.removeAllRanges();
        selection.addRange(this.range);
    }

    // 跑一個格式指令
    Run(act, value) {
        this.Back();
        document.execCommand('styleWithCSS', false, false);
        document.execCommand(act, false, value);
        this.Moved();
    }

    // 按了一顆工具、一行裡的按鈕
    Act(button) {
        const act = button.dataset.act;
        const Do = {
            size: () => this.Open(this.querySelector('[data-menu="size"]')),
            color: () => this.Open(this.querySelector('[data-menu="color"]')),
            link: () => this.OpenLink(),
            image: () => { this.Back(); this.pick.click(); },
            'link-apply': () => this.Link(),
            'link-drop': () => this.Unlink(),
            'link-shut': () => { this.Row(''); this.Back(); },
            width: () => this.Width(Number(button.dataset.width)),
            align: () => this.Align(button.dataset.align),
            'image-drop': () => this.DropImage(),
        };
        if (Do[act]) Do[act]();
        else this.Run(act);
        // 工具列記住最後按的那一顆（Tab 回來時停在它）
        if (this.tools.includes(button)) this.Rove(button, false);
    }

    // 工具列：← → 在工具之間移動，Home、End 到頭尾；↓ 打開選單
    BarKey(event) {
        const at = this.tools.indexOf(event.target.closest('.rf-tool'));
        if (at < 0) return;
        const to = { ArrowRight: at + 1, ArrowLeft: at - 1, Home: 0, End: this.tools.length - 1 }[event.key];
        if (to !== undefined) {
            event.preventDefault();
            this.Rove(this.tools[(to + this.tools.length) % this.tools.length], true);
        }
        if (event.key === 'ArrowDown' && this.tools[at].hasAttribute('aria-haspopup')) {
            event.preventDefault();
            this.Act(this.tools[at]);
        }
    }

    // 工具列只有一個 tab 停點：停在 one
    Rove(one, focus) {
        this.tools.forEach((each) => { each.tabIndex = each === one ? 0 : -1; });
        if (focus) one.focus();
    }

    // 打開一張選單：貼在按鈕下方，打勾的是游標所在的字現在的樣子，焦點到打勾的那一項
    Open(menu) {
        if (this.open === menu) {
            this.Shut(true);
            return;
        }
        this.Shut(false);
        this.Moved();
        const now = (this.now || {})[menu.dataset.menu];
        menu.querySelectorAll('.dropdown-item').forEach((item) => item.setAttribute('aria-checked', String((item.dataset.size || item.dataset.color) === now)));
        menu.classList.add('show');
        menu.showPopover();
        this.open = menu;
        this.Button(menu).setAttribute('aria-expanded', 'true');
        this.Place(menu);
        (menu.querySelector('[aria-checked="true"]') || menu.querySelector('.dropdown-item')).focus();
    }

    // 收起選單；back 是焦點回到那一顆按鈕
    Shut(back) {
        const menu = this.open;
        if (!menu) return;
        this.open = null;
        menu.classList.remove('show');
        if (menu.matches(':popover-open')) menu.hidePopover();
        this.Button(menu).setAttribute('aria-expanded', 'false');
        if (back) this.Button(menu).focus();
    }

    // 選單貼在按鈕下方；下面放不下、上面比較寬就往上開；左右推回畫面裡（四邊留 8）
    Place(menu) {
        const box = this.Button(menu).getBoundingClientRect();
        const tall = menu.offsetHeight;
        const up = box.bottom + 4 + tall > window.innerHeight - 8 && box.top > window.innerHeight - box.bottom;
        menu.style.top = (up ? box.top - 4 - tall : box.bottom + 4) + 'px';
        menu.style.left = Math.max(8, Math.min(box.left, window.innerWidth - menu.offsetWidth - 8)) + 'px';
    }

    // 選單裡：↑ ↓ 移動、Home、End 到頭尾，Esc 收起回到按鈕，Tab 收起
    MenuKey(menu, event) {
        const items = [...menu.querySelectorAll('.dropdown-item')];
        const at = items.indexOf(document.activeElement);
        const to = { ArrowDown: at + 1, ArrowUp: at - 1, Home: 0, End: items.length - 1 }[event.key];
        if (to !== undefined) {
            event.preventDefault();
            items[(to + items.length) % items.length].focus();
        }
        if (event.key === 'Escape') {
            event.preventDefault();
            event.stopPropagation();
            this.Shut(true);
        }
        if (event.key === 'Tab') this.Shut(false);
    }

    // 選了選單裡的一項：套上那個大小、顏色，焦點回框裡
    Choose(menu, item) {
        this.Shut(false);
        if (item.dataset.size) this.Run('fontSize', RichField.sizes.find((one) => one.name === item.dataset.size).font);
        if (item.dataset.color) this.Run('foreColor', item.dataset.color);
    }

    // 工具列下面那一行：link、image 或空字串（都收起）
    Row(name) {
        this.querySelectorAll('.rf-row').forEach((row) => { row.hidden = row.dataset.row !== name; });
        if (this.Tool('link')) this.Tool('link').setAttribute('aria-expanded', String(name === 'link'));
        if (name !== 'link') this.Say('');
    }

    // 按「連結」：打開打網址那一行，游標在連結上時帶著現在的網址、多一顆「移除連結」
    OpenLink() {
        if (!this.querySelector('[data-row="link"]').hidden) {
            this.Row('');
            this.Back();
            return;
        }
        this.Pick(null);
        this.Moved();
        const anchor = this.Anchor();
        this.Row('link');
        this.url.value = anchor ? anchor.getAttribute('href') : '';
        this.querySelector('[data-act="link-drop"]').hidden = !anchor;
        this.url.focus();
        this.url.select();
    }

    // 游標所在（或選的那一段開頭）的連結
    Anchor() {
        const node = this.range ? this.range.startContainer : null;
        const element = node && (node.nodeType === 1 ? node : node.parentElement);
        const anchor = element && element.closest('a');
        return anchor && this.edit.contains(anchor) ? anchor : null;
    }

    // 套上連結：http、https、mailto 開頭的才收，www. 開頭的補 https://；沒選字時插入一段寫著網址的連結，游標在連結上時改那一個的網址
    Link() {
        const typed = this.url.value.trim();
        const url = /^www\./i.test(typed) ? 'https://' + typed : typed;
        if (url === '') {
            this.Say('要填網址');
            this.url.focus();
            return;
        }
        if (!/^(https?:\/\/|mailto:)\S+$/i.test(url)) {
            this.Say('網址要是 http、https 或 mailto 開頭');
            this.url.focus();
            return;
        }
        const anchor = this.Anchor();
        this.Row('');
        this.Back();
        if (anchor && this.range.collapsed) {
            anchor.setAttribute('href', url);
            this.Changed();
            return;
        }
        if (this.range && this.range.collapsed) {
            const text = url.replace(/^mailto:/i, '');
            const holder = document.createElement('div');
            holder.append(Object.assign(document.createElement('a'), { href: url, textContent: text }));
            document.execCommand('insertHTML', false, holder.innerHTML);
            return;
        }
        this.Run('createLink', url);
    }

    // 移除連結：游標在連結上時整個連結拿掉，字留著
    Unlink() {
        const anchor = this.Anchor();
        this.Row('');
        this.Back();
        if (anchor && this.range.collapsed) {
            const range = document.createRange();
            range.selectNodeContents(anchor);
            this.range = range;
            this.Back(true);
        }
        this.Run('unlink');
    }

    // 點一張圖：框起來、整張選起來，工具列下面那一行換成圖片大小；null 是取消
    Pick(image) {
        if (this.chosen) this.chosen.classList.remove('rf-chosen');
        this.chosen = image;
        if (!image) {
            if (!this.querySelector('[data-row="image"]').hidden) this.Row('');
            return;
        }
        image.classList.add('rf-chosen');
        const range = document.createRange();
        range.selectNode(image);
        const selection = document.getSelection();
        selection.removeAllRanges();
        selection.addRange(range);
        this.range = range.cloneRange();
        this.Row('image');
        this.Pressed();
    }

    // 圖片大小那幾顆：現在的寬度是哪一種就亮哪一顆
    Pressed() {
        const width = Number(this.chosen ? this.chosen.getAttribute('width') : 0);
        const natural = this.chosen ? this.chosen.naturalWidth : 0;
        const found = RichField.widths.find((one) => one.width && one.width === width) || (width === natural || !width ? RichField.widths[3] : null);
        this.querySelectorAll('[data-act="width"]').forEach((one) => {
            const on = Boolean(found) && Number(one.dataset.width) === found.width;
            one.setAttribute('aria-pressed', String(on));
            one.classList.toggle('active', on);
        });
        const align = this.chosen && this.chosen.getAttribute('align') === 'left' ? 'left' : '';
        this.querySelectorAll('[data-act="align"]').forEach((one) => {
            const on = one.dataset.align === align;
            one.setAttribute('aria-pressed', String(on));
            one.classList.toggle('active', on);
        });
    }

    // 圖片和字怎麼排：left 是圖靠左、字排在右邊，空字串是圖單獨一行
    Align(align) {
        const image = this.chosen;
        if (!image) return;
        RichField.Side(image, align);
        this.Pressed();
        this.Changed();
    }

    // 圖靠左、字排在右邊：align 屬性（信箱都認得）加上和字之間的空隙；不是 left 就拿掉
    static Side(image, align) {
        if (align === 'left') {
            image.setAttribute('align', 'left');
            image.setAttribute('style', 'float: left; margin: 0 13px 5px 0');
            return;
        }
        image.removeAttribute('align');
        image.removeAttribute('style');
    }

    // 換圖片的寬度：0 是原始大小
    Width(width) {
        const image = this.chosen;
        if (!image) return;
        image.setAttribute('width', String(width || image.naturalWidth));
        image.removeAttribute('height');
        this.Pressed();
        this.Changed();
    }

    // 移除選的那張圖
    DropImage() {
        const image = this.chosen;
        if (!image) return;
        this.Pick(null);
        const range = document.createRange();
        range.selectNode(image);
        this.range = range;
        this.Back(true);
        this.Run('delete');
    }

    // 框裡放得下的寬度（圖片最寬這麼寬）
    Room() {
        const style = getComputedStyle(this.edit);
        return Math.max(1, Math.floor(this.edit.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)));
    }

    // 插入圖片：一張一張插在游標的位置，寬度最多跟框一樣寬；不是 PNG、JPG、GIF，或超過 1MB 的不插入，寫原因
    async Images(files) {
        for (const file of files) {
            const got = await RichField.Read(file);
            if (got.why) {
                this.Say(got.why);
                continue;
            }
            const holder = document.createElement('div');
            const image = document.createElement('img');
            image.setAttribute('src', got.src);
            image.setAttribute('alt', String(file.name || '').replace(/\.[^.]+$/, ''));
            image.setAttribute('width', String(Math.min(got.natural, this.Room())));
            holder.append(image);
            this.Back();
            document.execCommand('insertHTML', false, holder.innerHTML);
        }
    }

    // 一張圖讀成 data: 網址：只收 PNG、JPG、GIF；比 960px 寬的 PNG、JPG 先縮成 960px 寬，縮好還超過 1MB 的不收；回 { src, natural } 或 { why }
    static async Read(blob) {
        if (!RichField.kinds.includes(blob.type)) return { why: '圖片要是 PNG、JPG 或 GIF' };
        const url = URL.createObjectURL(blob);
        const probe = await new Promise((done) => {
            const one = new Image();
            one.onload = () => done(one);
            one.onerror = () => done(null);
            one.src = url;
        });
        if (!probe || !probe.naturalWidth) {
            URL.revokeObjectURL(url);
            return { why: '圖片要是 PNG、JPG 或 GIF' };
        }
        const wide = blob.type !== 'image/gif' && probe.naturalWidth > RichField.widest;
        const natural = wide ? RichField.widest : probe.naturalWidth;
        const canvas = document.createElement('canvas');
        canvas.width = natural;
        canvas.height = Math.max(1, Math.round(probe.naturalHeight * natural / probe.naturalWidth));
        if (wide) canvas.getContext('2d').drawImage(probe, 0, 0, canvas.width, canvas.height);
        const out = wide ? await new Promise((done) => canvas.toBlob((one) => done(one || blob), blob.type, .9)) : blob;
        URL.revokeObjectURL(url);
        if (out.size > RichField.most) return { why: '圖片一張最多 1MB' };
        const src = await new Promise((done) => {
            const reader = new FileReader();
            reader.onload = () => done(String(reader.result));
            reader.onerror = () => done('');
            reader.readAsDataURL(out);
        });
        return src ? { src, natural } : { why: '圖片要是 PNG、JPG 或 GIF' };
    }

    // 貼進來的內容裡不是 data: 的圖：從它的網址拿來換成 data: 網址，拿不到的拿掉；回拿不到幾張
    static async Fetch(doc) {
        const far = [...doc.querySelectorAll('img')].filter((one) => !/^(data|cid):/i.test(String(one.getAttribute('src') || '').trim()));
        let lost = 0;
        for (const one of far) {
            const src = String(one.getAttribute('src') || '').trim();
            const blob = /^https?:\/\//i.test(src)
                ? await fetch(src, { mode: 'cors', credentials: 'omit', referrerPolicy: 'no-referrer' }).then((back) => (back.ok ? back.blob() : null)).catch(() => null)
                : null;
            const got = blob ? await RichField.Read(blob) : { why: 'lost' };
            if (got.src) {
                one.setAttribute('src', got.src);
                continue;
            }
            one.remove();
            lost += 1;
        }
        return lost;
    }

    // 貼上：剪貼簿有字就貼字（整理過的格式），只有圖才貼圖
    Paste(event) {
        const data = event.clipboardData;
        if (!data) return;
        event.preventDefault();
        this.Pick(null);
        const images = [...data.files].filter((file) => file.type.startsWith('image/'));
        const html = data.getData('text/html');
        const text = data.getData('text/plain');
        this.Insert(html, text, images);
    }

    // 拖進框裡：檔案插成圖，別的地方的字照貼上的做法；框裡自己拖動的照瀏覽器原本的做法
    Drop(event) {
        if (this.dragging) return;
        event.preventDefault();
        const data = event.dataTransfer;
        const point = document.caretRangeFromPoint ? document.caretRangeFromPoint(event.clientX, event.clientY) : null;
        if (point && this.edit.contains(point.startContainer)) {
            this.range = point;
            this.Back(true);
        }
        const images = [...data.files].filter((file) => file.type.startsWith('image/'));
        this.Insert(data.getData('text/html'), data.getData('text/plain'), images);
    }

    // 放進一段別的地方來的內容：有字就放整理過的內容（有 html 用 html，裡面的圖從網址拿來），沒有字才放剪貼簿裡的圖檔
    async Insert(html, text, images) {
        const raw = new DOMParser().parseFromString(String(html || ''), 'text/html');
        const worded = raw.body.textContent.trim() !== '' || (!html && text.trim() !== '');
        if (!worded && images.length) {
            this.Images(images);
            return;
        }
        const lost = html ? await RichField.Fetch(raw) : 0;
        RichField.big = false;
        const clean = html ? RichField.Clean(raw.body.innerHTML, true) : '';
        this.Back();
        if (clean) document.execCommand('insertHTML', false, clean);
        else if (text) document.execCommand('insertText', false, text);
        const says = [RichField.big && '圖片一張最多 1MB', lost > 0 && '有 ' + lost + ' 張圖片拿不到，請另存成檔案，再按「圖片」插入'].filter(Boolean);
        if (says.length) this.Say(says.join('；'));
    }

    // 框裡的按鍵：Ctrl+B、Ctrl+I、Ctrl+U 套格式（不給全站的快捷鍵）；Esc 取消選的圖
    EditKey(event) {
        const act = { b: 'bold', i: 'italic', u: 'underline' }[event.key.toLowerCase()];
        if (act && (event.ctrlKey || event.metaKey) && !event.altKey && !event.shiftKey) {
            event.preventDefault();
            event.stopPropagation();
            this.Run(act);
        }
        if (event.key === 'Escape' && this.chosen) {
            event.stopPropagation();
            const after = document.createRange();
            after.setStartAfter(this.chosen);
            this.Pick(null);
            this.range = after;
            this.Back(true);
        }
    }
}

customElements.define('rich-field', RichField);

class RichView extends HTMLElement {
    connectedCallback() {
        if (!this.frame) this.Draw();
    }

    disconnectedCallback() {
        if (this.watch) this.watch.disconnect();
        if (this.fit) window.removeEventListener('resize', this.fit);
    }

    // 畫：html 放進不能跑程式的 iframe（可以開新分頁，連結開出去的頁不受限）；html 屬性讀完就拿掉
    Draw() {
        const html = this.getAttribute('html') || '';
        this.removeAttribute('html');
        if (html.trim() === '') return;
        const frame = document.createElement('iframe');
        frame.className = 'rv-frame';
        frame.title = this.getAttribute('label') || '內文';
        frame.setAttribute('sandbox', 'allow-same-origin allow-popups allow-popups-to-escape-sandbox');
        frame.setAttribute('referrerpolicy', 'no-referrer');
        frame.addEventListener('load', () => this.Loaded());
        frame.srcdoc = this.Page(html);
        this.frame = frame;
        this.append(frame);
    }

    // iframe 裡的整頁：只准圖片、內嵌樣式、站台的字型；連結在新分頁打開；字照站台的樣子，圖最寬跟框一樣寬
    Page(html) {
        const look = getComputedStyle(this);
        const accent = getComputedStyle(document.documentElement).getPropertyValue('--accent').trim();
        const font = document.querySelector('link[href*="fonts.googleapis.com/css"]');
        const Quote = (text) => String(text).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');
        return '<!DOCTYPE html><html><head><meta charset="utf-8">'
            + '<meta http-equiv="Content-Security-Policy" content="default-src \'none\'; img-src data: cid: http: https:; style-src \'unsafe-inline\' https://fonts.googleapis.com; font-src https://fonts.gstatic.com data:">'
            + '<base target="_blank">'
            + (font ? '<link rel="stylesheet" href="' + Quote(font.href) + '">' : '')
            + '<style>html{height:auto;overflow-y:hidden;overflow-x:auto;color-scheme:light}'
            + 'body{margin:0;display:flow-root;font-family:' + look.fontFamily + ';font-size:' + look.fontSize + ';line-height:' + look.lineHeight + ';color:' + look.color + ';overflow-wrap:anywhere}'
            + 'img{max-width:100%;height:auto}a{color:' + accent + '}</style></head><body>' + html + '</body></html>';
    }

    // 讀好了：每個連結都在新分頁打開，高度跟著內容（圖讀好、框變寬變窄時重算）
    Loaded() {
        const doc = this.frame.contentDocument;
        if (!doc || !doc.documentElement) return;
        doc.querySelectorAll('a[href]').forEach((one) => {
            one.setAttribute('target', '_blank');
            one.setAttribute('rel', 'noopener noreferrer');
        });
        this.Fit();
        if (this.watch) this.watch.disconnect();
        this.watch = new ResizeObserver(() => this.Fit());
        this.watch.observe(doc.documentElement);
        doc.addEventListener('load', () => this.Fit(), true);
        this.fit = this.fit || (() => this.Fit());
        window.addEventListener('resize', this.fit);
    }

    // 高度 = 內容的高度（有橫的捲軸時加上捲軸）
    Fit() {
        const doc = this.frame && this.frame.contentDocument;
        const root = doc && doc.documentElement;
        if (!root) return;
        const bar = Math.max(0, this.frame.contentWindow.innerHeight - root.clientHeight);
        const height = Math.ceil(root.getBoundingClientRect().height) + bar;
        if (Math.abs(this.frame.offsetHeight - height) > 1) this.frame.style.height = height + 'px';
    }
}

customElements.define('rich-view', RichView);
