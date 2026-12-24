// 目錄搜尋：讓人員打字篩出標題對到的文章，沒有對到時寫找不到
(() => {
    const find = document.getElementById('docFind');
    const tree = document.getElementById('docTree');
    const none = document.getElementById('docNone');
    const folds = [...tree.querySelectorAll('[data-doc-fold]')];
    const leaves = [...tree.querySelectorAll('.doc-leaf')];

    folds.forEach(fold => { fold.dataset.was = String(fold.open); });

    find.addEventListener('input', () => {
        const word = find.value.trim().toLowerCase();

        leaves.forEach(leaf => { leaf.hidden = !leaf.dataset.docTitle.toLowerCase().includes(word); });

        folds.slice().reverse().forEach(fold => {
            const own = (fold.dataset.docTitle ?? '\u0000').toLowerCase().includes(word);
            const kept = own || [...fold.querySelectorAll('.doc-leaf, [data-doc-fold]')].some(one => !one.hidden);
            fold.hidden = !kept;
            fold.open = word === '' ? fold.dataset.was === 'true' : kept;
        });

        none.textContent = `找不到「${find.value.trim()}」`;
        none.hidden = folds.some(fold => !fold.hidden);
    });
})();
