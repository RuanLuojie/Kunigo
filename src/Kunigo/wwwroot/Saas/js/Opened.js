'use strict';

// 頁面讀好了：畫圖示，打開網址指到的那一個對話框（例：正要核准的裝置）
document.addEventListener('DOMContentLoaded', () => {
    window.lucide.createIcons();
    document.querySelectorAll('[data-open="modal"]').forEach((one) => window.bootstrap.Modal.getOrCreateInstance(one).show());
});
