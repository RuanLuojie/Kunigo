'use strict';

// SplitBar.js｜<split-bar>：上下兩塊中間的線，按住拖調兩塊的高度，按正中間那一顆收起下面那一塊、再按打開
//
// 放在兩塊的中間：<div>上面</div><split-bar keep="case" fold="信的內容"></split-bar><section>下面</section>
//   keep：記在這台瀏覽器的名稱；同一個名稱的下次打開還是上次的高度、有沒有收起
//   fold：下面那一塊叫什麼，寫在按鈕的名稱上（例：收起信的內容）
// 收起時下面那一塊只留最上面那一列（它的第一個元素），按那一列也打開
// 鍵盤：焦點在線上時，上下鍵一次調 5%
(function () {
    const least = 96;

    class SplitBar extends HTMLElement {
        connectedCallback() {
            if (this.firstChild) return;
            this.innerHTML = '<div class="sb-grab" role="separator" aria-orientation="horizontal" aria-label="調整高度" aria-valuemin="0" aria-valuemax="100" tabindex="0"></div>' +
                '<button type="button" class="sb-fold"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m6 9 6 6 6-6"></path></svg></button>';
            this.grab = this.firstElementChild;
            this.button = this.lastElementChild;
            const { share, low } = this.Kept();
            this.Size(share);
            this.Fold(low);

            this.button.addEventListener('click', () => { this.Fold(!this.hasAttribute('folded')); this.Keep(); });
            this.nextElementSibling.firstElementChild.addEventListener('click', () => { if (this.hasAttribute('folded')) { this.Fold(false); this.Keep(); } });
            this.grab.addEventListener('keydown', (event) => {
                const way = { ArrowUp: 5, ArrowDown: -5 }[event.key];
                if (!way) return;
                event.preventDefault();
                this.Drag((this.share + way) / 100 * this.parentElement.clientHeight);
                this.Keep();
            });
            this.grab.addEventListener('pointerdown', (event) => {
                if (event.button !== 0) return;
                const from = event.clientY;
                const was = this.nextElementSibling.offsetHeight;
                this.grab.setPointerCapture(event.pointerId);
                this.toggleAttribute('dragging', true);
                const Move = (now) => this.Drag(was + from - now.clientY);
                const Up = () => {
                    this.grab.removeEventListener('pointermove', Move);
                    this.toggleAttribute('dragging', false);
                    this.Keep();
                };
                this.grab.addEventListener('pointermove', Move);
                this.grab.addEventListener('lostpointercapture', Up, { once: true });
            });
        }

        // 上次的高度（下面那一塊佔幾 %）和有沒有收起
        Kept() {
            try { return { share: 50, low: false, ...JSON.parse(localStorage.getItem('split:' + this.getAttribute('keep'))) }; } catch { return { share: 50, low: false }; }
        }

        Keep() {
            localStorage.setItem('split:' + this.getAttribute('keep'), JSON.stringify({ share: this.share, low: this.hasAttribute('folded') }));
        }

        Size(share) {
            this.share = share;
            this.nextElementSibling.style.setProperty('--split', share + '%');
            this.grab.setAttribute('aria-valuenow', String(Math.round(share)));
        }

        // 下面那一塊換成 height 高：它有自己最小的高度，上面那一塊至少留 least
        Drag(height) {
            const above = this.previousElementSibling;
            const below = this.nextElementSibling;
            const room = above.offsetHeight + below.offsetHeight;
            this.Size(Math.max(parseFloat(getComputedStyle(below).minHeight), Math.min(room - least, height)) / this.parentElement.clientHeight * 100);
        }

        Fold(low) {
            this.toggleAttribute('folded', low);
            const name = (low ? '打開' : '收起') + this.getAttribute('fold');
            this.button.title = name;
            this.button.setAttribute('aria-label', name);
            this.button.setAttribute('aria-expanded', String(!low));
        }
    }

    customElements.define('split-bar', SplitBar);
})();
