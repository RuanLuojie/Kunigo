'use strict';

// 監控台（Areas/Saas/Views/Watch/Index.cshtml）：這一頁自己的兩件事，其他由 MonitorPage.js（現況）、ControlPage.js（設定）做。
//   1. 切換現況、設定：網址的 # 後面記著是哪一邊、哪一種（例：#set-mail），重新整理、按上一頁都回到那裡
//   2. 現況和設定看的是同一種：data-set 是一種功能在設定裡的代號；在一邊按了哪一種，另一邊跟著換
(function () {
    const by = (id) => document.getElementById(id);
    const board = by('mpBoard');
    const picks = by('cpPicks');
    const state = { side: 'now', key: '' };

    // 兩邊都換成現在這一種：那一邊已經是這一種、或它的清單還沒畫好時不動
    const Same = () => {
        const now = board.querySelector('.cp-part[data-set="' + state.key + '"]');
        if (now && !now.classList.contains('active')) now.click();
        const set = by('cp-pick-' + state.key);
        if (set && !set.classList.contains('active')) window.bootstrap.Tab.getOrCreateInstance(set).show();
    };
    const Show = (side, key) => {
        Object.assign(state, { side, key: key || state.key });
        const set = side === 'set';
        by('watchNow').hidden = set;
        by('watchSet').hidden = !set;
        by('watchBar').hidden = !set;
        [['watchTabNow', !set], ['watchTabSet', set]].forEach(([id, on]) => {
            by(id).classList.toggle('active', on);
            by(id).setAttribute('aria-selected', String(on));
            by(id).tabIndex = on ? 0 : -1;
        });
        Same();
    };
    const Go = (side, key) => {
        by('main').scrollTop = 0;
        Show(side, key);
        window.history.pushState(null, '', '#' + state.side + '-' + state.key);
    };
    const Read = () => {
        const [, side, key] = window.location.hash.match(/^#(now|set)-([a-z]+)$/) || ['', 'now', 'mail'];
        Show(side, key);
    };

    by('watchTabNow').addEventListener('click', () => Go('now'));
    by('watchTabSet').addEventListener('click', () => Go('set'));
    by('watchTabNow').closest('[role="tablist"]').addEventListener('keydown', (event) => {
        if (!['ArrowLeft', 'ArrowRight'].includes(event.key)) return;
        event.preventDefault();
        const other = state.side === 'set' ? 'watchTabNow' : 'watchTabSet';
        by(other).click();
        by(other).focus();
    });

    // 現況：按了一種；按了「到設定」的，換到設定那一邊
    board.addEventListener('click', (event) => {
        const hit = event.target.closest('[data-set]');
        if (!hit) return;
        event.preventDefault();
        if (!hit.classList.contains('cp-part')) Go('set', hit.dataset.set);
        else if (hit.dataset.set !== state.key) Go('now', hit.dataset.set);
    });
    // 設定：換了一種
    picks.addEventListener('shown.bs.tab', (event) => {
        const key = event.target.id.replace('cp-pick-', '');
        if (key !== state.key) Go('set', key);
    });
    // 清單第一次畫好時才換得到網址記的那一種
    new MutationObserver(Same).observe(picks, { childList: true });
    new MutationObserver(Same).observe(board, { childList: true });

    window.addEventListener('popstate', Read);
    Read();
})();
