'use strict';

// WebMail.js｜WebMail：收、寄自己公司信箱的信
//
// 畫面都是站台畫的：頁面只有外框，信件匣、清單、一封信、寫信、附件那一列各是一支部分視圖。這裡只做七件事：
//   1. 跟站台要每一塊的內容放進去；要不到時原本的留著，#wmSaid 寫連不上；信件匣換好，功能選單上 WebMail 右邊的未讀數（data-count="WebMail"）跟著收件匣的寫
//   2. 換信件匣、搜尋、只看未讀取、換排序：清單重新要；清單捲到最下面（#wmMore 進到畫面）要下一段
//   3. 看一封信：右邊換成它，清單上那一封亮著，信件匣右邊的數字重新要
//   4. 寫信、回覆、全部回覆、轉寄、點草稿：右邊換成那一份草稿的表單；打字停一秒就存；
//      離開表單時沒打過字、沒加過附件的草稿不留，其他的存起來；「捨棄」刪掉草稿；
//      寄不出去的原因寫在「寄出」那一列下面，填的字留著；寄出了換到寄件備份，右邊是剛寄的那一封
//   5. 附加檔案、移除附件：一個檔一個檔送，送完附件那一列重新要
//   6. 一封信的旗標、刪除、「⋯」裡的每一項，資料夾的刪除：把按鈕上寫的事送給站台，做完畫面重新要；做不了的原因寫在 #wmSaid
//   7. 新增資料夾、重新命名；每 30 秒清單和信件匣重新要一次（清單捲在最上面、這一頁在前面時）
//
// 標記上的約定：
//   #wmBox 框：有 data-open 是右邊開著（窄螢幕只留右邊）；data-mark、data-move、data-save、data-drop、data-attach、data-detach、data-files、data-folder、data-unfolder
//     是那件事的網址；data-lost 是連不上時寫的那一句
//   #wmSide 信件匣：data-swap 是它的網址；裡面 data-box 的是信件匣，值是它的代號，data-name 是它的名稱，data-who 是它的清單裡對方叫什麼；
//     data-rename 的是「重新命名」，值是資料夾的編號；#wmFolder 是新增資料夾、改名的表單
//   #wmQuery 清單的條件（#wmAt 哪一個信件匣、#wmFind 搜尋的字、only 只看未讀取、#wmSort 照什麼排、#wmDesc 方向），action 是清單的網址；#wmRows 清單
//     data-sort 的是排序選單的一項，值是照什麼排，data-desc 是它一開始的方向；#wmBy 寫現在照什麼排；#wmTurn 換方向，data-<排法> 是兩個方向各寫什麼
//   #wmOpen 看信的表單，action 是一封信的網址；清單的每一封信屬於它，value 是那一封的編號，id 是 wm-see-<編號>
//   #wmNew 寫信的表單，action 是寫信那一塊的網址；屬於它的按鈕 name 是怎麼開（new、reply、all、forward、draft），value 是原信或草稿的編號
//   #wmDo 只帶著防偽欄位；data-do 的按鈕按了，用它把按鈕上其他 data- 的值送到框上 data-<那件事> 的網址；data-then="leave" 是做完右邊回到還沒選信
//   #wmRead 右邊：#wmLetter 一封信（裡面 data-id 是它的編號、data-state 是它的狀態）、#wmWrite 寫信（表單的 id 是草稿的編號，data-kept 有值是離開時要留著）；
//     data-back 的是「返回」
(function () {
    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const box = One('#wmBox');
    const side = One('#wmSide');
    const rows = One('#wmRows');
    const read = One('#wmRead');
    const letter = One('#wmLetter');
    const write = One('#wmWrite');
    const said = One('#wmSaid');
    const query = One('#wmQuery');
    const open = One('#wmOpen');
    const fresh = One('#wmNew');
    const token = One('#wmDo');
    const turns = new WeakMap();
    let typing = 0;
    let saving = 0;
    let fading = 0;

    // 站台回的話寫在框的下緣，5 秒後收起來；空的就是收起來
    function Say(text) {
        clearTimeout(fading);
        said.textContent = text;
        said.hidden = !text;
        fading = setTimeout(() => { said.hidden = true; }, 5000);
    }

    // 跟站台要、送給站台：帶著內容就是送出；連不上、登入過期被帶去登入頁是 null，並寫連不上
    const ask = (url, body) => fetch(url, [body].filter(Boolean).map((one) => ({ method: 'POST', body: one }))[0])
        .then((back) => [back].filter((one) => one.ok && !one.redirected)[0] || null).catch(() => null)
        .then((back) => { [box.dataset.lost].filter(() => !back).forEach(Say); return back; });

    // 送一件事給站台：防偽欄位加上要送的值；回的是 {kind, message, id}，做不了的原因寫出來；做成了是 true
    function Post(url, values) {
        const body = new FormData(token);
        Object.entries(values).forEach(([name, value]) => body.append(name, value));

        return ask(url, body).then((back) => back && back.json()).then((answer) => {
            const done = Boolean(answer) && answer.kind === 'success';
            [answer].filter((one) => one && !done).forEach((one) => Say(one.message));
            return done;
        });
    }

    // 焦點移到一個看得到的元件上
    const Land = (target) => [target].filter((one) => one && one.offsetParent !== null).forEach((one) => one.focus());

    // 把要到的畫面放進一個容器：同一個容器連著要好幾次，只放最後一次的；焦點原本在裡面的，放回同一個編號的元件上
    function Put(target, url, body) {
        const turn = (turns.get(target) || 0) + 1;
        turns.set(target, turn);

        return ask(url, body).then((back) => back && back.text()).then((html) => {
            const got = typeof html === 'string';
            const mine = turns.get(target) === turn;
            const held = [document.activeElement].filter((one) => one && one.id && target.contains(one)).map((one) => one.id)[0];

            [html].filter(() => got && mine).forEach((one) => {
                target.innerHTML = one;
                window.lucide.createIcons();
                Land(document.getElementById(held));
            });

            return got && mine;
        });
    }

    // 右邊正在看的那一封、正在寫的那一份草稿的編號；都沒有是空字串
    const At = () => All('[name="id"]', write).map((one) => one.value).concat(All('[data-id]', letter).map((one) => one.dataset.id))[0] || '';

    // 清單現在的條件：哪一個信件匣、搜尋的字、只看未讀取、排序、右邊正在看哪一封
    const Terms = (more) => new URLSearchParams({ ...Object.fromEntries(new FormData(query)), at: At(), ...more });

    // 右邊出現哪一塊（letter 一封信、write 寫信），窄螢幕右邊開不開
    function Show(which, opened) {
        letter.hidden = which !== 'letter';
        write.hidden = which !== 'write';
        box.toggleAttribute('data-open', opened);
    }

    // 排序的按鈕上寫的字：照什麼排、現在的方向
    function Labels() {
        const sort = One('#wmSort').value;
        One('#wmBy span').textContent = '依' + All('[data-sort]', query).filter((one) => one.dataset.sort === sort)[0].textContent;
        One('#wmTurn').textContent = One('#wmTurn').dataset[sort].split(',')[Number(One('#wmDesc').value)];
    }

    // 信件匣：每一個右邊的數字、現在看的那一個；資料夾的名稱打到一半就不換。換好之後，搜尋框和排序選單跟著現在看的那一個寫
    const Boxes = () => Promise.resolve(All('#wmFolderName', side).some((one) => one.value))
        .then((busy) => busy || Put(side, side.dataset.swap + '?' + new URLSearchParams({ box: One('#wmAt').value }))
            .then(() => All('#wm-box-inbox .wm-count', side).forEach((inbox) => All('[data-count="WebMail"]').forEach((one) => { one.textContent = inbox.textContent; })))
            .then(() => All('.wm-pick.active[data-box]', side).forEach((one) => {
                One('#wmAt').value = one.dataset.box;
                One('#wmFind').placeholder = '搜尋 ' + one.dataset.name;
                One('#wmWho').textContent = one.dataset.who;
                Labels();
            })));

    // 清單捲到最下面：要下一段換掉 #wmMore；要不到，5 秒後它還在畫面裡就再要
    const eye = new IntersectionObserver((seen) => seen.filter((one) => one.isIntersecting).forEach((one) => More(one.target)), { root: rows });
    const Watch = () => All('#wmMore:not([hidden])', rows).forEach((one) => eye.observe(one));

    function More(more) {
        eye.unobserve(more);
        ask(query.action + '?' + Terms({ skip: more.dataset.skip, part: more.dataset.part })).then((back) => back && back.text()).then((html) => {
            const got = typeof html === 'string';
            [more].filter((one) => one.isConnected).forEach((one) => {
                [html].filter(() => got).forEach((next) => { one.outerHTML = next; window.lucide.createIcons(); Watch(); });
                [one].filter(() => !got).forEach(() => setTimeout(() => eye.observe(one), 5000));
            });
        });
    }

    // 清單：從第一段重新要
    const List = () => Put(rows, query.action + '?' + Terms()).then(Watch);

    // 信件匣和清單都重新要
    const Fresh = () => Boxes().then(List);

    // 離開寫信的表單：沒打過字、沒加過附件的草稿不留，其他的存起來；表單收掉
    function Leave() {
        clearTimeout(saving);
        const left = All('form', write).map((form) => (form.dataset.kept
            ? ask(box.dataset.save, new FormData(form))
            : Post(box.dataset.drop, { id: One('[name="id"]', form).value })));
        write.innerHTML = '';

        return Promise.all(left);
    }

    // 看一封信：右邊換成它（給空的編號就是還沒選信）；清單上那一封亮著、狀態照站台回的寫；信件匣右邊的數字重新要
    function See(id) {
        const body = new FormData(open);
        body.set('id', id);

        return Leave().then(() => Put(letter, open.action, body)).then(() => {
            All('.wm-item.active', rows).forEach((one) => { one.classList.remove('active'); one.removeAttribute('aria-current'); });
            All('[data-id]', letter).forEach((shown) => [document.getElementById('wm-see-' + shown.dataset.id)].filter(Boolean).forEach((one) => {
                one.classList.add('active');
                one.setAttribute('aria-current', 'true');
                one.dataset.state = shown.dataset.state;
            }));
            Show('letter', Boolean(At()));
            Boxes();
        });
    }

    // 存草稿：表單上現在的字送給站台，「寄出」那一列寫存好了
    function Save() {
        clearTimeout(saving);
        All('form', write).forEach((form) => ask(box.dataset.save, new FormData(form)).then((back) => back && back.json())
            .then((answer) => [answer].filter(Boolean).forEach((one) => { All('#wmSaved', form).forEach((line) => { line.textContent = one.message; }); List(); })));
    }

    // 附件那一列重新要
    const Files = () => All('#wmFiles', write).map((one) => Put(one, box.dataset.files + '?' + new URLSearchParams({ id: At() })))[0];

    // 換信件匣：搜尋的字清掉，清單重新要
    side.addEventListener('click', (event) => [event.target.closest('[data-box]')].filter(Boolean).forEach((one) => {
        One('#wmAt').value = one.dataset.box;
        One('#wmFind').value = '';
        Leave().then(() => Show('letter', false)).then(Fresh);
    }));

    // 「重新命名」：名稱和編號帶進最後一列的輸入框
    side.addEventListener('click', (event) => [event.target.closest('[data-rename]')].filter(Boolean).forEach((one) => {
        One('#wmFolder [name="id"]').value = one.dataset.rename;
        One('#wmFolderName').value = one.dataset.name;
        Land(One('#wmFolderName'));
    }));

    // 新增資料夾、改名：存不了的原因寫在輸入框下面
    side.addEventListener('submit', (event) => {
        event.preventDefault();
        const form = event.target;
        const body = new FormData(token);
        new FormData(form).forEach((value, name) => body.append(name, value));

        ask(box.dataset.folder, body).then((back) => back && back.json()).then((answer) => [answer].filter(Boolean).forEach((one) => {
            const done = one.kind === 'success';
            One('#wmFolderSays', form).textContent = [one.message].filter(() => !done)[0] || '';
            [form].filter(() => done).forEach((filled) => { filled.reset(); One('[name="id"]', filled).value = ''; Fresh(); });
        }));
    });
    side.addEventListener('input', () => All('#wmFolderSays', side).forEach((one) => { one.textContent = ''; }));

    // 搜尋：打字停 0.3 秒、按 Enter 就找；只看未讀取：一換就找
    query.addEventListener('submit', (event) => {
        event.preventDefault();
        clearTimeout(typing);
        List();
    });
    One('#wmFind').addEventListener('input', () => {
        clearTimeout(typing);
        typing = setTimeout(List, 300);
    });
    query.addEventListener('change', (event) => [event.target].filter((one) => one.name === 'only').forEach(List));

    // 照什麼排：選一項，方向回到那一項一開始的方向；方向的按鈕：反過來
    query.addEventListener('click', (event) => [event.target.closest('[data-sort]')].filter(Boolean).forEach((one) => {
        One('#wmSort').value = one.dataset.sort;
        One('#wmDesc').value = one.dataset.desc;
        Labels();
        List();
    }));
    One('#wmTurn').addEventListener('click', () => {
        One('#wmDesc').value = String(1 - Number(One('#wmDesc').value));
        Labels();
        List();
    });

    // 點清單的一封：看那一封；窄螢幕清單收起來了，焦點到信的主旨
    open.addEventListener('submit', (event) => {
        event.preventDefault();
        See(event.submitter.value).then(() => [One('#wmTitle', letter)].filter(() => rows.offsetParent === null).forEach(Land));
    });

    // 「返回」：右邊收起來，回到清單；寫到一半的照離開表單的做法；焦點到剛才那一封，清單上沒有它就到「寫信」
    read.addEventListener('click', (event) => [event.target.closest('[data-back]')].filter(Boolean).forEach(() => {
        const id = At();
        Leave().then(() => {
            box.removeAttribute('data-open');
            Fresh().then(() => Land(document.getElementById('wm-see-' + id) || One('#wmCompose')));
        });
    }));

    // 「寫信」「回覆」「全部回覆」「轉寄」、點草稿：先離開正在寫的那一份，右邊換成新的那一份草稿的表單
    fresh.addEventListener('submit', (event) => {
        event.preventDefault();
        const kind = event.submitter.name;
        const body = new FormData(fresh);
        body.set('kind', kind);
        body.set('id', event.submitter.value);

        Leave().then(() => Put(write, fresh.action, body)).then((got) => [got].filter(Boolean).forEach(() => {
            Show('write', true);
            Fresh();
            Land(One(['#wm-body', '#wm-to'][Number(['new', 'forward'].includes(kind))], write));
        }));
    });

    // 「捨棄」：這份草稿刪掉，右邊回到還沒選信
    write.addEventListener('click', (event) => [event.target.closest('#wmCancel')].filter(Boolean).forEach(() => {
        clearTimeout(saving);
        Post(box.dataset.drop, { id: At() }).then(() => {
            write.innerHTML = '';
            Show('letter', false);
            Fresh();
            Land(One('#wmCompose'));
        });
    }));

    // 打字：這份草稿要留著；寄不出去的原因收起來；停一秒就存
    write.addEventListener('input', (event) => [event.target].filter((one) => one.name).forEach((one) => {
        one.form.dataset.kept = '1';
        All('#wmSays', write).forEach((line) => { line.textContent = ''; });
        clearTimeout(saving);
        saving = setTimeout(Save, 1000);
    }));

    // 附加檔案：一個檔一個檔送，加不上的原因寫在「寄出」那一列下面；送完附件那一列重新要
    write.addEventListener('change', (event) => [event.target].filter((one) => one.id === 'wmPickFile').forEach((picker) => {
        const form = One('form', write);
        const says = One('#wmSays', form);
        form.dataset.kept = '1';

        [...picker.files].reduce((before, file) => before.then(() => {
            const body = new FormData(token);
            body.set('id', At());
            body.set('file', file);
            return ask(box.dataset.attach, body).then((back) => back && back.json())
                .then((answer) => [answer].filter((one) => one && one.kind !== 'success').forEach((one) => { says.textContent = one.message; }));
        }), Promise.resolve()).then(() => { picker.value = ''; Files(); Save(); });
    }));

    // 「寄出」：寄不出去的原因寫在那一列下面；寄出了換到寄件備份，右邊是剛寄的那一封
    write.addEventListener('submit', (event) => {
        event.preventDefault();
        clearTimeout(saving);
        const form = event.target;
        const send = One('#wmSend', form);
        send.disabled = true;

        ask(form.action, new FormData(form)).then((back) => back && back.json()).then((answer) => {
            const done = Boolean(answer) && answer.kind === 'success';
            send.disabled = false;
            One('#wmSays', form).textContent = [answer].filter((one) => one && !done).map((one) => one.message)[0] || '';

            [answer].filter(() => done).forEach((one) => {
                write.innerHTML = '';
                One('#wmAt').value = 'sent';
                One('#wmFind').value = '';
                See(one.id).then(Fresh).then(() => Land(One('#wmTitle', letter)));
            });
        });
    });

    // data-do 的按鈕（旗標、刪除、「⋯」裡的每一項、移除附件、刪除資料夾）：按鈕上寫的事送給站台，做完畫面重新要
    box.addEventListener('click', (event) => [event.target.closest('[data-do]')].filter(Boolean).forEach((one) => {
        const { do: what, then, ...values } = one.dataset;

        Post(box.dataset[what], values).then((done) => [done].filter(Boolean).forEach(() => {
            [what].filter((name) => name === 'detach').forEach(Files);
            [what].filter((name) => name === 'mark' || name === 'move').forEach(() => See([values.id].filter(() => then !== 'leave')[0] || '').then(List));
            [what].filter((name) => name === 'unfolder').forEach(Fresh);
        }));
    }));

    // 每 30 秒：清單捲在最上面、這一頁在前面時，清單和信件匣重新要
    setInterval(() => [rows].filter((one) => !document.hidden && one.scrollTop === 0).forEach(Fresh), 30000);

    Fresh();
})();
