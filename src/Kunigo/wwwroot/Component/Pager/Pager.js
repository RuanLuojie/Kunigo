'use strict';

// 翻頁：認標記上的 data-pager-role（prev、text、next），樣子在 Pager.css。

(function () {
    // 第幾頁／共幾頁；第一頁沒有上一頁、最後一頁沒有下一頁；按了交給 go(要翻到的頁)。
    window.Pager = function (nav, page, pages, go) {
        const prev = nav.querySelector('[data-pager-role="prev"]');
        const next = nav.querySelector('[data-pager-role="next"]');

        nav.querySelector('[data-pager-role="text"]').textContent = page + ' / ' + pages;
        prev.disabled = page <= 1;
        next.disabled = page >= pages;
        prev.onclick = () => go(page - 1);
        next.onclick = () => go(page + 1);
    };
})();
