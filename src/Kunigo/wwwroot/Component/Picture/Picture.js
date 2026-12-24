'use strict';

(function () {
    const pictures = ['image/png', 'image/jpeg', 'image/webp', 'image/svg+xml'];

    // 看得到的部分平均是什麼顏色：縮成 32 × 32 再照透明度加權；整張透明是空字串
    function Tone(image) {
        const small = document.createElement('canvas');
        small.width = small.height = 32;
        const pen = small.getContext('2d');
        pen.drawImage(image, 0, 0, 32, 32);
        const dots = pen.getImageData(0, 0, 32, 32).data;
        const sum = [0, 0, 0, 0];
        for (let at = 0; at < dots.length; at += 4) {
            [0, 1, 2].forEach((one) => { sum[one] += dots[at + one] * dots[at + 3]; });
            sum[3] += dots[at + 3];
        }
        return sum[3] === 0 ? '' : '#' + sum.slice(0, 3).map((one) => Math.round(one / sum[3]).toString(16).padStart(2, '0')).join('');
    }

    // 畫成一張：照指定的大小畫，存成指定的格式
    function Paint(image, width, height, type) {
        const canvas = document.createElement('canvas');
        canvas.width = width;
        canvas.height = height;
        canvas.getContext('2d').drawImage(image, 0, 0, width, height);
        return new Promise((done) => canvas.toBlob(done, type, .9));
    }

    // 讀一張圖：SVG、WebP 換成 PNG，PNG、JPG 太大就縮小，GIF 照原檔；ask 是 { kinds 收哪幾種, longest 最長那一邊幾像素, most 最多幾位元組 }；回 { blob, width, height, tone }，不收的回 { why: 'kind' 或 'big' }
    window.ReadPicture = async function (file, ask) {
        if (!ask.kinds.includes(file.type)) return { why: 'kind' };
        const url = URL.createObjectURL(file);
        try {
            const image = new Image();
            image.src = url;
            await image.decode();
            const tone = Tone(image);
            if (tone === '') return { why: 'kind' };

            const longest = Math.max(image.naturalWidth, image.naturalHeight);
            const drawn = file.type === 'image/svg+xml';
            const type = file.type === 'image/jpeg' ? 'image/jpeg' : 'image/png';
            let scale = drawn ? ask.longest / longest : Math.min(1, ask.longest / longest);
            let made = { blob: file, width: image.naturalWidth, height: image.naturalHeight, tone };
            let redraw = file.type !== 'image/gif' && (drawn || file.type === 'image/webp' || scale < 1 || file.size > ask.most);
            while (redraw) {
                const width = Math.max(1, Math.round(image.naturalWidth * scale));
                const height = Math.max(1, Math.round(image.naturalHeight * scale));
                made = { blob: await Paint(image, width, height, type), width, height, tone };
                redraw = made.blob.size > ask.most && Math.max(width, height) > 200;
                scale *= .8;
            }
            return made.blob.size > ask.most ? { why: 'big' } : made;
        } catch {
            return { why: 'kind' };
        } finally {
            URL.revokeObjectURL(url);
        }
    };

    // 一點的亮度，照 WCAG 的算法
    const Light = (r, g, b) => [r, g, b].map((one) => one / 255).map((one) => (one <= .04045 ? one / 12.92 : ((one + .055) / 1.055) ** 2.4)).reduce((sum, one, at) => sum + one * [.2126, .7152, .0722][at], 0);
    const Rgb = (color) => [1, 3, 5].map((at) => parseInt(color.slice(at, at + 2), 16));

    // 畫布上的一塊點
    const Dots = (canvas) => canvas.getContext('2d').getImageData(0, 0, canvas.width, canvas.height).data;

    // 裁掉四周的空白：四個角都透明，或四個角同一個顏色，照它裁；整張都是空白是 null
    function Trim(canvas) {
        const dots = Dots(canvas);
        const { width, height } = canvas;
        const Spot = (x, y) => (y * width + x) * 4;
        const corners = [Spot(0, 0), Spot(width - 1, 0), Spot(0, height - 1), Spot(width - 1, height - 1)];
        const Near = (one, other) => (dots[one + 3] < 12 && dots[other + 3] < 12) || [0, 1, 2, 3].every((at) => Math.abs(dots[one + at] - dots[other + at]) < 12);
        const box = [width, height, -1, -1];
        const plain = corners.every((one) => Near(one, corners[0]));
        for (let y = 0; y < height; y += 1) {
            for (let x = 0; x < width; x += 1) {
                if (plain && Near(Spot(x, y), corners[0])) continue;
                box[0] = Math.min(box[0], x);
                box[1] = Math.min(box[1], y);
                box[2] = Math.max(box[2], x);
                box[3] = Math.max(box[3], y);
            }
        }
        if (box[2] < 0) return null;
        const cut = document.createElement('canvas');
        cut.width = box[2] - box[0] + 1;
        cut.height = box[3] - box[1] + 1;
        cut.getContext('2d').drawImage(canvas, -box[0], -box[1]);
        return cut;
    }

    // 後面要墊什麼顏色：標誌的邊有一成以上跟淺色底、深色底分不出來，就挑分得最清楚的那一個；不用墊是空字串。整張沒有透明的不用墊
    function Plates(canvas) {
        const dots = Dots(canvas);
        const { width, height } = canvas;
        const Clear = (x, y) => x < 0 || y < 0 || x >= width || y >= height || dots[(y * width + x) * 4 + 3] < 128;
        const edge = [];
        let clear = 0;
        for (let y = 0; y < height; y += 1) {
            for (let x = 0; x < width; x += 1) {
                if (Clear(x, y)) clear += 1;
                else if (Clear(x - 1, y) || Clear(x + 1, y) || Clear(x, y - 1) || Clear(x, y + 1)) {
                    const at = (y * width + x) * 4;
                    edge.push(Light(dots[at], dots[at + 1], dots[at + 2]));
                }
            }
        }
        const Faint = (color) => {
            const ground = Light(...Rgb(color));
            return edge.filter((one) => (Math.max(one, ground) + .05) / (Math.min(one, ground) + .05) < 2).length / Math.max(1, edge.length);
        };
        const Pick = (ground, others) => (clear < width * height * .01 || Faint(ground) < .1 ? '' : others.map((color) => ({ color, faint: Faint(color) })).sort((one, other) => one.faint - other.faint)[0].color);
        return { plate_light: Pick('#fbfbfa', ['#1b1b1a', '#767672']), plate_dark: Pick('#202124', ['#fbfbfa', '#767672']), solid: clear < width * height * .01 };
    }

    // 圖示：正方形，標誌放中間；ground 是底色，空字串是透明；fill 是標誌佔多寬
    function Icon(canvas, size, ground, fill, round) {
        const icon = document.createElement('canvas');
        icon.width = icon.height = size;
        const pen = icon.getContext('2d');
        pen.imageSmoothingQuality = 'high';
        if (ground) {
            pen.fillStyle = ground;
            pen.beginPath();
            pen.roundRect(0, 0, size, size, round ? size * .19 : 0);
            pen.fill();
        }
        const scale = size * fill / Math.max(canvas.width, canvas.height);
        pen.drawImage(canvas, (size - canvas.width * scale) / 2, (size - canvas.height * scale) / 2, canvas.width * scale, canvas.height * scale);
        return new Promise((done) => icon.toBlob(done, 'image/png'));
    }

    // 讀站台樣式的一張圖：use 是 logo（裁掉空白、做好每一種大小的圖示）、share（裁成 1200 × 630）、wall（最長 2560）；回 { about 大小和要墊的底, files 要送的檔 }，不收的回 { why: 'kind' 或 'big' }
    window.ReadSitePicture = async function (file, use) {
        if (!pictures.includes(file.type)) return { why: 'kind' };
        if (file.size > 10 * 1024 * 1024) return { why: 'big' };
        const url = URL.createObjectURL(file);
        try {
            const image = new Image();
            image.src = url;
            await image.decode();
            const drawn = file.type === 'image/svg+xml';
            const canvas = document.createElement('canvas');
            const pen = () => { const one = canvas.getContext('2d', { willReadFrequently: use === 'logo' }); one.imageSmoothingQuality = 'high'; return one; };

            if (use !== 'logo') {
                const wide = use === 'share' ? { width: 1200, height: 630 } : null;
                const scale = wide ? Math.max(wide.width / image.naturalWidth, wide.height / image.naturalHeight) : 2560 / Math.max(image.naturalWidth, image.naturalHeight);
                const last = wide || drawn ? scale : Math.min(1, scale);
                const size = { width: Math.max(1, Math.round(image.naturalWidth * last)), height: Math.max(1, Math.round(image.naturalHeight * last)) };
                Object.assign(canvas, wide || size);
                const board = pen();
                board.fillStyle = '#ffffff';
                board.fillRect(0, 0, canvas.width, canvas.height);
                board.drawImage(image, (canvas.width - size.width) / 2, (canvas.height - size.height) / 2, size.width, size.height);
                const blob = await new Promise((done) => canvas.toBlob(done, 'image/jpeg', .88));
                return { about: { width: canvas.width, height: canvas.height }, files: [{ name: 'picture', blob }] };
            }

            const scale = 1024 / Math.max(image.naturalWidth, image.naturalHeight);
            const last = drawn ? scale : Math.min(1, scale);
            Object.assign(canvas, { width: Math.max(1, Math.round(image.naturalWidth * last)), height: Math.max(1, Math.round(image.naturalHeight * last)) });
            pen().drawImage(image, 0, 0, canvas.width, canvas.height);
            const cut = Trim(canvas);
            if (cut === null) return { why: 'kind' };

            const { plate_light, plate_dark, solid } = Plates(cut);
            const corner = Dots(canvas);
            const own = solid ? '#' + [0, 1, 2].map((at) => corner[at].toString(16).padStart(2, '0')).join('') : '';
            const plate = plate_light || plate_dark;
            const made = [
                ['picture', new Promise((done) => cut.toBlob(done, 'image/png'))],
                ['48', Icon(cut, 48, plate, plate ? .74 : 1, true)],
                ['96', Icon(cut, 96, '', plate ? .74 : 1)],
                ...[180, 192, 512].map((size) => [String(size), Icon(cut, size, own || plate_light || '#fbfbfa', .72)])
            ];
            const files = await Promise.all(made.map(async ([name, blob]) => ({ name, blob: await blob })));
            return { about: { width: cut.width, height: cut.height, plate_light, plate_dark }, files };
        } catch {
            return { why: 'kind' };
        } finally {
            URL.revokeObjectURL(url);
        }
    };
})();
