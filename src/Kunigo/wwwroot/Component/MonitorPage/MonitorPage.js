'use strict';

(function () {
    const box = document.getElementById('mpBoard');
    const lost = document.getElementById('mpLost');
    const All = (selector, root) => [...root.querySelectorAll(selector)];
    const again = performance.getEntriesByType('navigation')[0].type !== 'navigate';
    let url = (again && (history.state || {}).board) || box.dataset.load;
    let turn = 0;
    let said = null;
    let asking = false;

    // 直接處理的樣子：再按一次的那一句、做完的結果和復原，內容換新之後照樣在
    function Show() {
        const line = document.getElementById('mpSaid');
        const sure = document.getElementById('mpSure');
        asking = asking && sure !== null;
        if (sure) {
            sure.hidden = !asking;
            document.getElementById('mpAct').hidden = asking;
        }
        line.replaceChildren();
        if (!said) return;
        line.append(Object.assign(document.createElement('span'), { className: said.bad ? 'sp-warn' : 'sp-done', textContent: said.text }));
        if (said.undo) line.append(Object.assign(document.createElement('button'), { type: 'button', id: 'mpUndo', className: 'btn btn-link p-0 text-nowrap', textContent: '復原' }));
    }

    // 送一個動作：做完寫結果，現況跟著變；能復原的 10 秒內可以復原
    async function Send(address, body, undo) {
        const back = await window.Ask(address, { method: 'POST', body });
        const answer = back ? await back.json().catch(() => null) : null;
        const done = answer !== null && answer.kind === 'success';
        const mine = said = { text: answer ? answer.message : window.Lost(), bad: !done, undo: done && undo ? { address: undo, body } : null };
        asking = false;
        if (mine.undo) setTimeout(() => { mine.undo = null; if (said === mine) Show(); }, Number(document.body.dataset.undo) * 1000);
        await Load(url, '#mpUndo');
    }

    // 長條提示：在一根長條的正上方寫出它的數字、時間，沒給是哪一根就收掉
    function Tell(chart, slot) {
        const tip = chart.querySelector('.mp-tip');
        All('.mp-at', chart).forEach((one) => one.classList.remove('mp-at'));
        tip.hidden = !slot;
        if (!slot) return;
        slot.classList.add('mp-at');
        tip.firstElementChild.textContent = slot.dataset.says + ' ' + chart.dataset.unit;
        tip.lastElementChild.textContent = slot.dataset.when;
        const plot = chart.querySelector('.mp-plot');
        const middle = plot.offsetLeft + slot.offsetLeft + slot.offsetWidth / 2;
        tip.style.left = Math.max(0, Math.min(chart.clientWidth - tip.offsetWidth, middle - tip.offsetWidth / 2)) + 'px';
        tip.style.top = Math.max(0, plot.offsetTop + plot.clientHeight - slot.firstElementChild.offsetHeight - tip.offsetHeight - 6) + 'px';
    }

    // 跟站台要內容放進來：焦點、長條圖上正在看的那一根留在原來那一個上。連要兩次，只放後面那一次的
    async function Load(next, after) {
        const mine = turn += 1;
        url = next;
        history.replaceState({ ...history.state, board: url }, '');
        const back = await window.Ask(url);
        const html = back ? await back.text().catch(() => null) : null;
        if (mine !== turn) return;

        lost.hidden = html !== null;
        if (html === null) return;

        const held = box.contains(document.activeElement) ? document.activeElement.id : null;
        const marks = All('.mp-at', box).map((slot) => [slot.closest('.mp-chart').id, [...slot.parentNode.children].indexOf(slot)]);
        box.innerHTML = html;
        window.lucide.createIcons();
        Show();
        marks.forEach(([id, no]) => {
            const chart = document.getElementById(id);
            if (chart) Tell(chart, All('.mp-slot', chart)[no]);
        });
        if (held !== null) (document.getElementById(held) || (after && box.querySelector(after)) || box.querySelector('.cp-part.active')).focus({ preventScroll: true });
    }

    // 工作區不在看得到的地方（手機上它排在右邊那幾塊下面）：捲到工作區
    function Reveal() {
        const main = document.getElementById('main');
        const work = document.getElementById('mpWork');
        const top = work.getBoundingClientRect().top - main.getBoundingClientRect().top;
        if (top < 0 || top > main.clientHeight / 2) work.scrollIntoView({ block: 'start' });
    }

    box.addEventListener('submit', async (event) => {
        const form = event.target;
        event.preventDefault();
        if (document.getElementById('mpSure') && !asking) {
            asking = true;
            said = null;
            Show();
            document.getElementById('mpYes').focus();
            return;
        }
        window.Sending(form, true, event.submitter);
        await Send(form.action, new FormData(form), form.dataset.undo);
        window.Sending(form, false);
    });

    box.addEventListener('click', async (event) => {
        if (event.target.id === 'mpNo') { asking = false; Show(); document.getElementById('mpAct').focus(); }
        if (event.target.id === 'mpUndo') { event.target.disabled = true; await Send(said.undo.address, said.undo.body); }

        const one = event.target.closest('#mpBoard [data-load]');
        if (!one) return;
        said = null;
        asking = false;
        await Load(one.dataset.load, one.dataset.after);
        if (one.hasAttribute('data-reveal')) Reveal();
    });

    box.addEventListener('change', (event) => {
        if (!event.target.matches('combo-field.mp-range')) return;
        const next = new URL(url, location.href);
        next.searchParams.set('range', event.target.value);
        next.searchParams.delete('page');
        Load(next.href);
    });

    setInterval(() => { if (!document.hidden && !box.querySelector('.cbf-trigger[aria-expanded="true"]')) Load(url); }, 15000);
    document.addEventListener('visibilitychange', () => { if (!document.hidden) Load(url); });

    box.addEventListener('pointerover', (event) => {
        const slot = event.target.closest('.mp-slot');
        if (slot) Tell(slot.closest('.mp-chart'), slot);
    });
    box.addEventListener('pointerout', (event) => {
        const chart = event.target.closest('.mp-chart');
        if (chart && !chart.contains(event.relatedTarget)) Tell(chart);
    });
    box.addEventListener('focusout', (event) => {
        if (event.target.isConnected && event.target.matches('.mp-chart')) Tell(event.target);
    });
    box.addEventListener('keydown', (event) => {
        const chart = event.target;
        if (!chart.matches('.mp-chart') || !['ArrowLeft', 'ArrowRight'].includes(event.key)) return;
        event.preventDefault();
        const slots = All('.mp-slot', chart);
        const now = slots.findIndex((one) => one.classList.contains('mp-at'));
        const from = now < 0 ? slots.length : now;
        Tell(chart, slots[Math.max(0, Math.min(slots.length - 1, from + (event.key === 'ArrowRight' ? 1 : -1)))]);
    });

    Load(url);
})();
