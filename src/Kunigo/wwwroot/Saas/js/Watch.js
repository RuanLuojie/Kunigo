'use strict';

(function () {
    const by = (id) => document.getElementById(id);
    const board = by('mpBoard');
    const state = { side: 'now', part: 'mail', page: '' };

    // 現況換成現在這一種：已經是這一種、或還沒畫好時不動
    const Same = () => {
        const now = board.querySelector('button.cp-part[data-set="' + state.part + '"]');
        if (now && !now.classList.contains('active')) now.click();
    };
    const Show = (side, name, item) => {
        const set = side === 'set';
        state.side = side;
        if (set) state.page = name;
        else state.part = name || state.part;
        by('watchNow').hidden = set;
        by('watchSet').hidden = !set;
        by('watchBar').hidden = !set;
        [['watchTabNow', !set], ['watchTabSet', set]].forEach(([id, on]) => {
            by(id).classList.toggle('active', on);
            by(id).setAttribute('aria-selected', String(on));
            by(id).tabIndex = on ? 0 : -1;
        });
        if (set) window.ControlPage.Open(state.page, item);
        else Same();
    };
    const Go = (side, name, item) => {
        by('main').scrollTop = 0;
        Show(side, name, item);
        window.history.pushState(null, '', '#' + [side, side === 'set' ? state.page : state.part, side === 'set' && state.page && by('cp-' + state.page).dataset.item].filter(Boolean).join('-'));
    };
    const Read = () => {
        const [, side, , name, , item] = window.location.hash.match(/^#(now|set)(-([a-z]+))?(-(\d+))?$/) || ['', 'now', '', ''];
        Show(side, name || '', item);
    };

    by('watchTabNow').addEventListener('click', () => Go('now', ''));
    by('watchTabSet').addEventListener('click', () => Go('set', ''));
    by('watchTabNow').closest('[role="tablist"]').addEventListener('keydown', (event) => {
        if (!['ArrowLeft', 'ArrowRight'].includes(event.key)) return;
        event.preventDefault();
        const other = state.side === 'set' ? 'watchTabNow' : 'watchTabSet';
        by(other).click();
        by(other).focus();
    });

    board.addEventListener('click', (event) => {
        const hit = event.target.closest('[data-set]');
        if (!hit) return;
        event.preventDefault();
        if (!hit.matches('button.cp-part')) Go('set', hit.dataset.set);
        else if (hit.dataset.set !== state.part) Go('now', hit.dataset.set);
    });
    [by('cpPicks'), by('cpBody')].forEach((box) => box.addEventListener('click', (event) => {
        const hit = event.target.closest('[data-open]');
        if (hit) Go('set', hit.dataset.open, hit.dataset.item);
    }));
    by('cpBack').addEventListener('click', () => Go('set', (by('cp-' + state.page)?.dataset.back) || ''));
    new MutationObserver(Same).observe(board, { childList: true });

    window.addEventListener('popstate', Read);
    Read();
})();
