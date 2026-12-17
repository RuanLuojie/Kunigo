/**
 * 使用說明的文件目錄搜尋：只留名稱有那個字的文章和它的上層；沒打字時照原樣
 * 「這篇文章」跟著捲動標出那一節是 Bootstrap 的 Scrollspy，不在這裡
 */
(() => {
    const find = document.getElementById('docFind');
    const tree = document.getElementById('docTree');
    const none = document.getElementById('docNone');
    const folds = [...tree.querySelectorAll('[data-doc-fold]')];
    const leaves = [...tree.querySelectorAll('.doc-leaf')];

    // 記下每一層原本有沒有展開，清掉搜尋時照原樣
    folds.forEach(fold => { fold.dataset.was = String(fold.open); });

    find.addEventListener('input', () => {
        const word = find.value.trim().toLowerCase();

        // 文章：名稱有那個字的留著
        leaves.forEach(leaf => { leaf.hidden = !leaf.dataset.docTitle.toLowerCase().includes(word); });

        // 上層：從裡往外，自己名稱有那個字、或底下還留著一篇的留著；搜尋時展開，沒打字時照原樣
        folds.slice().reverse().forEach(fold => {
            const own = (fold.dataset.docTitle ?? '\u0000').toLowerCase().includes(word);
            const kept = own || [...fold.querySelectorAll('.doc-leaf, [data-doc-fold]')].some(one => !one.hidden);
            fold.hidden = !kept;
            fold.open = { true: kept, false: fold.dataset.was === 'true' }[word !== ''];
        });

        // 一篇都沒有
        none.textContent = `找不到「${find.value.trim()}」`;
        none.hidden = folds.some(fold => !fold.hidden);
    });
})();
