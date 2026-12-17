'use strict';

// MonitorPage.js｜監控台：看現在怎樣、哪裡要注意的頁共用的行為
//
// 內容都是站台畫的，一整塊是一支部分視圖。這裡只做四件事：
//   1. 換內容：按了有 data-load（網址）的、換了「看多久」，跟站台要那一個網址的內容放進 #mpBoard
//   2. 每 15 秒用同一個網址再要一次；分頁沒在看時不要，回來馬上要；要不到時露出 #mpLost，舊的內容留著
//   3. 記住現在看的是哪一個網址的內容：離開這一頁再按瀏覽器的上一頁、重新整理，回到同一個內容；從選單、連結打開是一開始的樣子
//   4. 長條圖：滑鼠移到的、左右鍵移到的那一根，寫出它的數字和時間
//
// 標記上的約定：
//   data-after：換好後按的那一顆不在了，焦點到它指的那一個；data-reveal：換好後捲到工作區（#mpWork）
//   .mp-chart 的 data-unit 是單位；.mp-slot 的 data-says、data-when 是那一根的數字、時間
(function () {
    const box = document.getElementById('mpBoard');
    const lost = document.getElementById('mpLost');
    const All = (selector, root) => [...root.querySelectorAll(selector)];
    const again = performance.getEntriesByType('navigation')[0].type !== 'navigate';
    let url = (again && (history.state || {}).board) || box.dataset.load;
    let turn = 0;

    // 在一根長條的正上方寫出它的數字、時間；沒有給是哪一根就收掉
    function Tell(chart, slot) {
        const tip = chart.querySelector('.mp-tip');
        All('.mp-at', chart).forEach((one) => one.classList.remove('mp-at'));
        tip.hidden = !slot;
        [slot].filter(Boolean).forEach((one) => {
            one.classList.add('mp-at');
            tip.firstElementChild.textContent = one.dataset.says + ' ' + chart.dataset.unit;
            tip.lastElementChild.textContent = one.dataset.when;
            const plot = chart.querySelector('.mp-plot');
            const middle = plot.offsetLeft + one.offsetLeft + one.offsetWidth / 2;
            tip.style.left = Math.max(0, Math.min(chart.clientWidth - tip.offsetWidth, middle - tip.offsetWidth / 2)) + 'px';
            tip.style.top = Math.max(0, plot.offsetTop + plot.clientHeight - one.firstElementChild.offsetHeight - tip.offsetHeight - 6) + 'px';
        });
    }

    // 跟站台要內容放進來：焦點、長條圖上正在看的那一根留在原來那一個上。連要兩次，只放後面那一次的；登入過期就整頁重新打開
    async function Load(next, after) {
        const mine = turn += 1;
        url = next;
        history.replaceState({ ...history.state, board: url }, '');
        const back = await fetch(url).catch(() => null);
        [back].filter((one) => one && one.redirected).forEach(() => location.reload());
        const html = await [back].filter((one) => one && one.ok && !one.redirected).map((one) => one.text().catch(() => null)).concat([null])[0];

        [mine].filter((one) => one === turn).forEach(() => { lost.hidden = html !== null; });
        [html].filter((one) => mine === turn && one !== null).forEach((one) => {
            const held = [document.activeElement].filter((now) => box.contains(now)).map((now) => now.id);
            const marks = All('.mp-at', box).map((slot) => [slot.closest('.mp-chart').id, [...slot.parentNode.children].indexOf(slot)]);
            box.innerHTML = one;
            window.lucide.createIcons();
            marks.map(([id, no]) => [document.getElementById(id), no]).filter(([chart]) => chart).forEach(([chart, no]) => Tell(chart, All('.mp-slot', chart)[no]));
            [...held.filter(Boolean).map((id) => '#' + CSS.escape(id)), ...(held.length > 0 ? [after, '.cp-part.active'] : [])].filter(Boolean)
                .map((selector) => box.querySelector(selector)).filter(Boolean).slice(0, 1).forEach((now) => now.focus({ preventScroll: true }));
        });
    }

    // 工作區不在看得到的地方（手機上它排在右邊那幾塊下面）：捲到工作區
    function Reveal() {
        const main = document.getElementById('main');
        const work = document.getElementById('mpWork');
        const top = work.getBoundingClientRect().top - main.getBoundingClientRect().top;
        [work].filter(() => top < 0 || top > main.clientHeight / 2).forEach((one) => one.scrollIntoView({ block: 'start' }));
    }

    box.addEventListener('click', (event) => [event.target.closest('[data-load]')].filter((one) => one && one !== box)
        .forEach((one) => Load(one.dataset.load, one.dataset.after).then(() => [one].filter((now) => now.hasAttribute('data-reveal')).forEach(Reveal))));

    // 換看多久：其他的照現在看的，要注意的回到第一頁
    box.addEventListener('change', (event) => [event.target.closest('combo-field.mp-range')].filter(Boolean).forEach((one) => {
        const next = new URL(url, location.href);
        next.searchParams.set('range', one.value);
        next.searchParams.delete('page');
        Load(next.href);
    }));

    // 每 15 秒更新：「看多久」的清單開著時等下一次，清單不會被換掉
    setInterval(() => [box].filter(() => !document.hidden && !box.querySelector('.cbf-trigger[aria-expanded="true"]')).forEach(() => Load(url)), 15000);
    document.addEventListener('visibilitychange', () => [box].filter(() => !document.hidden).forEach(() => Load(url)));

    // 長條圖：滑鼠移到、移開；左右鍵一根一根移，第一下從最右邊那一根開始；焦點離開就收掉
    box.addEventListener('pointerover', (event) => [event.target.closest('.mp-slot')].filter(Boolean).forEach((slot) => Tell(slot.closest('.mp-chart'), slot)));
    box.addEventListener('pointerout', (event) => [event.target.closest('.mp-chart')].filter((chart) => chart && !chart.contains(event.relatedTarget)).forEach((chart) => Tell(chart)));
    box.addEventListener('focusout', (event) => [event.target].filter((one) => one.isConnected && one.matches('.mp-chart')).forEach((chart) => Tell(chart)));
    box.addEventListener('keydown', (event) => [event.target].filter((one) => one.matches('.mp-chart') && ['ArrowLeft', 'ArrowRight'].includes(event.key)).forEach((chart) => {
        event.preventDefault();
        const slots = All('.mp-slot', chart);
        const now = slots.findIndex((one) => one.classList.contains('mp-at'));
        const from = now < 0 ? slots.length : now;
        Tell(chart, slots[Math.max(0, Math.min(slots.length - 1, from + (event.key === 'ArrowRight' ? 1 : -1)))]);
    }));

    Load(url);
})();
