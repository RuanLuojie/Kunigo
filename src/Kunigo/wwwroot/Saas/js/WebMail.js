'use strict';

// WebMail.js｜WebMail：收、寄自己公司信箱的信
//
// 畫面都是站台畫的：頁面只有外框，信件匣、清單、一封信、寫信、附件那一列、設定各是一支部分視圖。這裡只做九件事：
//   1. 跟站台要每一塊的內容放進去；要不到時原本的留著，#wmSaid 寫連不上；信件匣換好，功能選單上 WebMail 右邊的未讀數（data-count="WebMail"）跟著收件匣的寫
//   2. 換信件匣、搜尋（目前信件匣或所有信件匣）、全部／未讀取／篩選、換排序：清單重新要；清單捲到最下面（#wmMore 進到畫面）要下一段
//   3. 看一封信：右邊換成它，清單上那一封亮著，信件匣右邊的數字重新要
//   4. 寫信、回覆、全部回覆、轉寄、點草稿：右邊換成那一份草稿的表單；新開的還沒寫進資料庫，第一次存（打字停一秒、加減附件、寄出）時站台才開這份草稿；
//      存是一次一個照順序送，第一次存回的編號放進表單，之後存同一份；收件者、副本、密件副本打字時底下列出建議；
//      離開表單時打過字、加減過附件的存起來，其他的什麼都不寫；重新整理、關掉分頁時還沒送的字用 sendBeacon 送；「捨棄」刪掉存過的草稿；
//      寄不出去的原因寫在「寄出」那一列下面，填的字留著；寄出了換到寄件備份，右邊是剛寄的那一封
//   5. 附加檔案、移除附件：一個檔一個檔送，送完附件那一列重新要
//   6. 一封信的旗標、刪除、「⋯」裡的每一項，資料夾的刪除、全部標成已讀取，規則的刪除：把按鈕上寫的事送給站台，做完畫面重新要；做不了的原因寫在 #wmSaid
//   7. 新增資料夾、子資料夾、重新命名；子資料夾收起、展開（收起來的記在這台電腦，下次打開一樣）
//   8. 設定：清單和讀信兩欄換成一整塊設定（簽名和規則），關閉、返回、按信件匣、寫信都回到信件；存簽名、建立和儲存規則，存不了的原因寫在那一塊；
//      規則的表單開在「新增規則」或那一條的位置（跟站台要開著表單的規則那一塊），改條件時「同時套用到現在符合的 N 封信」的 N 跟站台重新要；
//      一封收到的信的「用寄件者建立規則」打開設定的「規則」，新增的表單填好寄件者
//   9. 每 30 秒清單和信件匣重新要一次（清單捲在最上面、這一頁在前面時）
//
// 標記上的約定：
//   #wmBox 框：有 data-open 是右邊開著（窄螢幕只留右邊）；有 data-set 是設定開著（清單和讀信兩欄收起來，窄螢幕只留設定）；data-mark、data-move、data-save、data-drop、data-attach、data-detach、data-files、data-folder、data-unfolder、
//     data-readall、data-settings、data-rules、data-rulecount、data-unrule 是那件事的網址；data-lost 是連不上時寫的那一句
//   #wmSide 信件匣：data-swap 是它的網址；裡面 data-box 的是信件匣，值是它的代號，data-name 是它的名稱，data-who 是它的清單裡對方叫什麼；
//     data-rename 的是「重新命名」，值是資料夾的編號；#wmFolder 是新增資料夾、改名的表單；data-sub 的是「新增子資料夾」，值是資料夾的編號，
//     那一份表單是 data-under 同一個編號的 .wm-sub；data-twist 的是收起、展開，值是資料夾的編號；收起來的編號記在 localStorage 的 wmShut
//   #wmQuery 清單的條件（#wmAt 哪一個信件匣、#wmScope 搜尋範圍、#wmFind 搜尋的字、only 全部／未讀取／篩選的那一項（#wmPicked）、#wmSort 照什麼排、#wmDesc 方向），
//     action 是清單的網址；#wmRows 清單；data-scope 的是搜尋範圍選單的一項、data-only 的是篩選選單的一項
//     data-sort 的是排序選單的一項，值是照什麼排，data-desc 是它一開始的方向；#wmBy 寫現在照什麼排；#wmTurn 換方向，data-<排法> 是兩個方向各寫什麼
//   #wmOpen 看信的表單，action 是一封信的網址；清單的每一封信屬於它，value 是那一封的編號，id 是 wm-see-<編號>
//   #wmNew 寫信的表單，action 是寫信那一塊的網址；屬於它的按鈕 name 是怎麼開（new、reply、all、forward、draft），value 是原信或草稿的編號
//   #wmDo 只帶著防偽欄位；data-do 的按鈕按了，用它把按鈕上其他 data- 的值送到框上 data-<那件事> 的網址；data-then="leave" 是做完右邊回到還沒選信
//   #wmRead 右邊：#wmLetter 一封信（裡面 data-id 是它的編號、data-state 是它的狀態）、#wmWrite 寫信（表單的 id 是草稿的編號，新開還沒存過是空的；data-kept 有值是離開時要存，data-dirty 有值是有字還沒送；
//     #wmSuggest 是收件者的建議，每一項 data-address 是信箱、data-find 是比的字）；data-back 的是「返回」
//   #wmSettings 設定那一整塊（「簽名」「規則」兩個分頁，#wmRules 規則那一塊；data-rule-open 打開規則的表單，值是 new 或那一條的編號，data-rule-shut 收起來；
//     #FormDataRule 裡 data-count 的格子改了要重算 #wmRuleCount（「同時套用」勾選方塊的名稱一起改），data-pick 的勾選方塊旁邊是 fid 為那個值的下拉，選了下拉就勾上它；#wmRuleSaid 寫剛建立、儲存的結果）；#wmGear 打開設定，data-unset 的（「關閉」、窄螢幕的「返回」）關掉設定；
//   一封信的「⋯」裡 data-rule-from 的是「用寄件者建立規則」，值是那一封的編號
(function () {
    const One = (selector, root) => (root || document).querySelector(selector);
    const All = (selector, root) => [...(root || document).querySelectorAll(selector)];

    const box = One('#wmBox');
    const side = One('#wmSide');
    const rows = One('#wmRows');
    const read = One('#wmRead');
    const letter = One('#wmLetter');
    const write = One('#wmWrite');
    const settings = One('#wmSettings');
    const said = One('#wmSaid');
    const query = One('#wmQuery');
    const open = One('#wmOpen');
    const fresh = One('#wmNew');
    const token = One('#wmDo');
    const turns = new WeakMap();
    let typing = 0;
    let saving = 0;
    let line = Promise.resolve();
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

    // 設定開不開：開著時清單和讀信兩欄換成設定那一整塊
    const Setting = (on) => box.toggleAttribute('data-set', on);

    // 規則那一塊重新要，表單開在 open（new 是新增，規則的編號是編輯那一條，空的是收起來）；設定開著時資料夾新增、改名、刪除後，選資料夾的選項和規則跟著換
    const Rules = (open) => Put(One('#wmRules', settings), box.dataset.rules + '?' + new URLSearchParams({ open: open || '' }));

    // 規則那一塊收起表單之後焦點回到哪裡：編輯的那一條的「編輯」，新增的是「新增規則」
    const Back = (id) => Land(One('#wmRuleEdit-' + id, settings) || One('#wmRuleOpen', settings));

    // 排序的按鈕上寫的字：照什麼排、現在的方向
    function Labels() {
        const sort = One('#wmSort').value;
        One('#wmBy span').textContent = '依' + All('[data-sort]', query).filter((one) => one.dataset.sort === sort)[0].textContent;
        One('#wmTurn').textContent = One('#wmTurn').dataset[sort].split(',')[Number(One('#wmDesc').value)];
    }

    // 收起來的資料夾的編號
    const Shut = () => (localStorage.getItem('wmShut') || '').split(' ').filter(Boolean);
    const Keep = (ids) => localStorage.setItem('wmShut', [...new Set(ids)].join(' '));

    // 搜尋框的提示字：搜尋所有信件匣時寫「所有信件匣」，其他寫現在看的那一個
    const Place = () => All('.wm-pick.active[data-box]', side).forEach((one) => {
        One('#wmFind').placeholder = '搜尋 ' + ['所有信件匣'].filter(() => One('#wmScope').value === 'all').concat([one.dataset.name])[0];
    });

    // 搜尋範圍：換成 scope（空的是目前信件匣），按鈕和選單跟著寫
    function Scope(scope) {
        One('#wmScope').value = scope;
        All('[data-scope]', query).forEach((one) => {
            const on = one.dataset.scope === scope;
            one.classList.toggle('active', on);
            one.toggleAttribute('aria-current', on);
            [one].filter(() => on).forEach(() => { One('#wmWhere span').textContent = one.textContent; });
        });
        Place();
    }

    // 窄螢幕收成一列的信件匣：展開著的，重新要之後也展開著
    function Unfold(open) {
        All('#wmPicks', side).forEach((one) => one.classList.toggle('show', open));
        All('[data-bs-target="#wmPicks"]', side).forEach((one) => one.setAttribute('aria-expanded', String(open)));
    }

    // 信件匣：每一個右邊的數字、現在看的那一個；資料夾的名稱打到一半就不換。換好之後，搜尋框和排序選單跟著現在看的那一個寫
    const Boxes = () => Promise.resolve(All('#wmFolderName, .wm-sub [name="name"]', side).some((one) => one.value))
        .then((busy) => busy || Promise.resolve(All('#wmPicks.show', side).length > 0).then((open) => Put(side, side.dataset.swap + '?' + new URLSearchParams({ box: One('#wmAt').value, shut: Shut().join(' ') }))
            .then(() => Unfold(open)))
            .then(() => All('#wm-box-inbox .wm-count', side).forEach((inbox) => All('[data-count="WebMail"]').forEach((one) => { one.textContent = inbox.textContent; })))
            .then(() => All('.wm-pick.active[data-box]', side).forEach((one) => {
                One('#wmAt').value = one.dataset.box;
                One('#wmWho').textContent = one.dataset.who;
                Place();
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

    // 離開寫信的表單：打過字、加減過附件的存起來（還沒存過的這時才開成草稿），其他的什麼都不寫；表單收掉
    function Leave() {
        const left = All('form', write).filter((form) => form.dataset.kept).map((form) => Save(form));
        clearTimeout(saving);
        write.innerHTML = '';

        return Promise.all(left);
    }

    // 看一封信：右邊換成它（給空的編號就是還沒選信；stay 是 1 時是重新畫同一封，不記看過了）；清單上那一封亮著、狀態和念出來的名稱照站台回的寫；信件匣右邊的數字重新要
    function See(id, stay) {
        const body = new FormData(open);
        body.set('id', id);
        body.set('stay', stay || '');

        return Leave().then(() => Put(letter, open.action, body)).then(() => {
            All('.wm-item.active', rows).forEach((one) => { one.classList.remove('active'); one.removeAttribute('aria-current'); });
            All('[data-id]', letter).forEach((shown) => [document.getElementById('wm-see-' + shown.dataset.id)].filter(Boolean).forEach((one) => {
                one.classList.add('active');
                one.setAttribute('aria-current', 'true');
                one.dataset.state = shown.dataset.state;
                one.setAttribute('aria-label', ['', '未讀，'][Number(shown.dataset.state === 'unread')] + one.dataset.about);
            }));
            Show('letter', Boolean(At()));
            Boxes();
        });
    }

    // 送一次存草稿：送的是那一刻表單上的字；還沒存過的，站台開好草稿回的編號放進表單、信件匣的數字也重新要；「寄出」那一列寫存好了
    function Stash(form) {
        delete form.dataset.dirty;

        return ask(box.dataset.save, new FormData(form)).then((back) => back && back.json()).then((answer) => [answer].filter(Boolean).forEach((one) => {
            const made = All('[name="id"]', form).filter((id) => !id.value && one.kind === 'success');
            made.forEach((id) => { id.value = one.id; });
            All('#wmSaved', form).forEach((said) => { said.textContent = one.message; });
            [Fresh, List][Number(!made.length)]();
        }));
    }

    // 存草稿（沒給表單就是右邊那一份）：排在前一次存的後面送，第一次存回的編號下一次才帶得到，不會開出兩份
    function Save(form) {
        clearTimeout(saving);
        [form || One('form', write)].filter(Boolean).forEach((one) => { line = line.then(() => Stash(one)).catch(() => null); });

        return line;
    }

    // 這份表單要有草稿才做得了的事（附加檔案、移除附件、寄出）之前：還沒存過就先存一次，開好草稿；離開時要存
    function Made(form) {
        form.dataset.kept = '1';
        clearTimeout(saving);
        line = line.then(() => (One('[name="id"]', form).value ? null : Stash(form))).catch(() => null);

        return line;
    }

    // 附件那一列重新要
    const Files = () => All('#wmFiles', write).map((one) => Put(one, box.dataset.files + '?' + new URLSearchParams({ id: At() })))[0];

    // 換信件匣：設定開著就關掉，搜尋的字清掉、搜尋範圍回到目前信件匣，窄螢幕的信件匣收起來，右邊寫「選一封信來看」，清單重新要
    side.addEventListener('click', (event) => [event.target.closest('[data-box]:not([data-do])')].filter(Boolean).forEach((one) => {
        Setting(false);
        Unfold(false);
        One('#wmAt').value = one.dataset.box;
        One('#wmFind').value = '';
        One('#wmScope').value = '';
        Scope('');
        See('').then(Fresh);
    }));

    // 子資料夾前面的三角形：收起、展開，記在這台電腦；信件匣重新要
    side.addEventListener('click', (event) => [event.target.closest('[data-twist]')].filter(Boolean).forEach((one) => {
        const id = one.dataset.twist;
        Keep(Shut().filter((each) => each !== id).concat([id].filter(() => one.getAttribute('aria-expanded') === 'true')));
        Boxes().then(() => Land(One('[data-twist="' + id + '"]', side)));
    }));

    // 「新增子資料夾」：那個資料夾底下的表單出現，焦點到名稱；Esc 收起來
    side.addEventListener('click', (event) => [event.target.closest('[data-sub]')].filter(Boolean).forEach((one) => {
        All('.wm-sub', side).forEach((form) => { form.hidden = form.dataset.under !== one.dataset.sub; });
        All('.wm-sub[data-under="' + one.dataset.sub + '"] [name="name"]', side).forEach((name) => setTimeout(() => Land(name), 0));
    }));
    side.addEventListener('keydown', (event) => [event.target.closest('.wm-sub')].filter((form) => form && event.key === 'Escape').forEach((form) => {
        form.reset();
        form.hidden = true;
        Land(All('[data-sub="' + form.dataset.under + '"]', side).map((one) => One('[data-bs-toggle]', one.closest('.dropdown')))[0] || One('#wmCompose'));
    }));

    // 「重新命名」：名稱和編號帶進最後一列的輸入框
    side.addEventListener('click', (event) => [event.target.closest('[data-rename]')].filter(Boolean).forEach((one) => {
        One('#wmFolder [name="id"]').value = one.dataset.rename;
        One('#wmFolderName').value = one.dataset.name;
        Land(One('#wmFolderName'));
    }));

    // 新增資料夾、子資料夾、改名：存不了的原因寫在輸入框下面；開了子資料夾，上一層展開，焦點回到上一層
    side.addEventListener('submit', (event) => {
        event.preventDefault();
        const form = event.target;
        const body = new FormData(token);
        new FormData(form).forEach((value, name) => body.append(name, value));

        window.Sending(form, true, event.submitter);
        ask(box.dataset.folder, body).then((back) => back && back.json()).then((answer) => [answer].filter(Boolean).forEach((one) => {
            const done = one.kind === 'success';
            One('.wm-says', form).textContent = [one.message].filter(() => !done)[0] || '';
            [form].filter(() => done).forEach((filled) => {
                Keep(Shut().filter((each) => each !== filled.dataset.under));
                filled.reset();
                All('[name="id"]', filled).forEach((id) => { id.value = ''; });
                All('.wm-sub', side).forEach((sub) => { sub.hidden = true; });
                Fresh().then(() => [filled.dataset.under].filter(Boolean).forEach((id) => Land(document.getElementById('wm-box-' + id))));
                [box].filter((one) => one.hasAttribute('data-set')).forEach(() => Rules());
            });
        })).finally(() => window.Sending(form, false));
    });
    side.addEventListener('input', (event) => All('.wm-says', event.target.form || side).forEach((one) => { one.textContent = ''; }));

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
    query.addEventListener('change', (event) => [event.target].filter((one) => one.name === 'only').forEach((one) => {
        [one].filter(() => one.id !== 'wmPicked').forEach(() => Pick(null));
        List();
    }));

    // 篩選的按鈕和選單：選了 item 寫那一項的名字、那一項亮著；null 是沒選，寫「篩選」
    function Pick(item) {
        All('[data-only]', query).forEach((one) => { one.classList.toggle('active', one === item); one.toggleAttribute('aria-current', one === item); });
        One('#wmFilter span').textContent = [item].filter(Boolean).map((one) => One('span:last-child', one).textContent)[0] || '篩選';
    }

    // 篩選的一項：只看那一種的信
    query.addEventListener('click', (event) => [event.target.closest('[data-only]')].filter(Boolean).forEach((one) => {
        One('#wmPicked').value = one.dataset.only;
        One('#wmPicked').checked = true;
        Pick(one);
        List();
    }));

    // 搜尋範圍的一項：換範圍；有打字就重新找
    query.addEventListener('click', (event) => [event.target.closest('[data-scope]')].filter(Boolean).forEach((one) => {
        Scope(one.dataset.scope);
        List();
        Land(One('#wmFind'));
    }));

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

    // 打開設定：先離開正在寫的那一份（右邊回到「選一封信來看」），清單和讀信兩欄換成設定；from 是從哪一封收到的信打開（停在「規則」、新增的表單填好寄件者，焦點到寄件者包含），空的焦點到標題
    const Settle = (from) => [write.hidden].map((reading) => (reading ? Leave() : See('')))[0]
        .then(() => Put(settings, box.dataset.settings + '?' + new URLSearchParams({ from: from || '' })))
        .then((got) => [got].filter(Boolean).forEach(() => {
            Setting(true);
            Land(One([from].filter(Boolean).map(() => '#wmRuleSender')[0] || '#wmSetTitle', settings));
        }));

    // 齒輪：打開設定，停在「簽名」
    One('#wmGear').addEventListener('click', () => Settle(''));

    // 一封收到的信的「⋯」裡「用寄件者建立規則」：打開設定的「規則」，新增的表單填好這封信的寄件者
    letter.addEventListener('click', (event) => [event.target.closest('[data-rule-from]')].filter(Boolean).forEach((one) => Settle(one.dataset.ruleFrom)));

    // 「關閉」、窄螢幕的「返回」：設定關掉，回到信件清單和讀信；用鍵盤按的焦點回到齒輪（滑鼠、手指按的不移焦點，齒輪的提示框才不會自己跳出來）
    settings.addEventListener('click', (event) => [event.target.closest('[data-unset]')].filter(Boolean).forEach(() => {
        Setting(false);
        [One('#wmGear')].filter(() => event.detail === 0).forEach(Land);
    }));

    // 「新增規則」、一條規則的「編輯」：規則那一塊重新要，表單開在它的位置（編輯的帶好那一條現在的條件和動作），焦點到寄件者包含；
    // 「取消」：規則那一塊重新要，回到收起來的樣子，焦點回到那一條的「編輯」或「新增規則」
    settings.addEventListener('click', (event) => {
        [event.target.closest('[data-rule-open]')].filter(Boolean).forEach((open) => Rules(open.dataset.ruleOpen).then(() => Land(One('#wmRuleSender', settings))));
        [event.target.closest('[data-rule-shut]')].filter(Boolean).forEach((shut) => {
            const id = One('[name="id"]', shut.form).value;
            Rules().then(() => Back(id));
        });
    });

    // 存簽名、建立和儲存規則：編輯框超過字數時不送出、游標回到框裡（原因框下面已經寫了）；存不了的原因寫在那一塊；規則存好了那一塊重新要（清單照新的樣子、表單收起來），清單上面那一行寫結果（例：已建立規則，套用到 1 封信），焦點回到那一條的「編輯」；勾了同時套用的，信件匣和清單跟著重新要（規則的表單有一格叫 id，表單的 id 從屬性讀）
    settings.addEventListener('submit', (event) => {
        event.preventDefault();
        const form = event.target;
        const says = One('#wmSignSays, #wmRuleSays', form);
        const now = [One('[name="now"]', form)].some((one) => one && one.checked);

        const over = All('rich-field .rf-edit[aria-invalid="true"]', form);
        over.slice(0, 1).forEach((one) => one.focus());
        if (over.length > 0) return;

        window.Sending(form, true, event.submitter);
        ask(form.getAttribute('action'), new FormData(form)).then((back) => back && back.json()).then((answer) => [answer].filter(Boolean).forEach((one) => {
            const done = one.kind === 'success';
            says.textContent = one.message;
            says.classList.toggle('sp-warn', !done);
            [form.getAttribute('id')].filter((id) => done && id === 'FormDataRule').forEach(() => Rules().then(() => {
                [One('#wmRuleSaid', settings)].filter(Boolean).forEach((said) => { said.textContent = one.message; said.hidden = false; });
                Back(one.id);
            }));
            [form.getAttribute('id')].filter((id) => done && id === 'FormDataRule' && now).forEach(Fresh);
        })).finally(() => window.Sending(form, false));
    });

    // 改簽名、改規則（打字、勾選、選下拉）：上一次的結果收起來，簽名那一行回到說明
    const Calm = (event) => All('#wmSignSays, #wmRuleSays', event.target.closest('form') || settings).forEach((one) => {
        one.textContent = one.dataset.hint || '';
        one.classList.remove('sp-warn');
    });
    settings.addEventListener('input', Calm);
    settings.addEventListener('change', Calm);

    // 改規則的條件：停 300ms 照表單上現在的條件跟站台要「現在符合的 N 封信」的 N；連著改好幾次只用最後一次的
    // 一般的格子打字就算；下拉（寄件者、收件者）選好、打完離開（change）才算，打字的途中值還沒定
    let counting = 0;
    let counted = 0;
    const Recount = (one) => {
        clearTimeout(counting);
        counting = setTimeout(() => {
            const turn = ++counted;
            ask(box.dataset.rulecount, new FormData(one.closest('form'))).then((back) => back && back.json())
                .then((count) => [One('#wmRuleCount', settings)].filter((shown) => shown && typeof count === 'number' && turn === counted).forEach((shown) => {
                    shown.textContent = count;
                    All('#wmRuleNow', settings).forEach((now) => now.setAttribute('aria-label', '同時套用到現在符合的 ' + count + ' 封信'));
                }));
        }, 300);
    };
    settings.addEventListener('input', (event) => [event.target.closest('#FormDataRule [data-count]')].filter((one) => one && one.tagName !== 'COMBO-FIELD').forEach(Recount));
    settings.addEventListener('change', (event) => [event.target.closest('#FormDataRule combo-field[data-count]')].filter(Boolean).forEach(Recount));

    // 動作旁邊的下拉（移到哪一個資料夾、加哪一種分類）一直可以選：選了一項就勾上那個動作；取消勾選時選好的值留著
    settings.addEventListener('change', (event) => [event.target.closest('#FormDataRule combo-field')].filter((one) => one && one.value).forEach((one) => {
        All('[data-pick="' + one.getAttribute('fid') + '"]', settings).forEach((tick) => { tick.checked = true; });
    }));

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
            Setting(false);
            Fresh();
            Land(One(['#wm-body', '#wm-to'][Number(['new', 'forward'].includes(kind))], write));
        }));
    });

    // 「捨棄」：等正在送的存草稿送完，存過的這份草稿刪掉（沒存過的什麼都不寫），右邊寫「選一封信來看」，焦點到「寫信」
    write.addEventListener('click', (event) => [event.target.closest('#wmCancel')].filter(Boolean).forEach(() => {
        const form = One('form', write);
        clearTimeout(saving);
        write.innerHTML = '';
        line.then(() => All('[name="id"]', form).filter((id) => id.value).map((id) => Post(box.dataset.drop, { id: id.value }))[0])
            .then(() => See('')).then(Fresh).then(() => Land(One('#wmCompose')));
    }));

    // 打字：這份草稿要留著、有字還沒送；寄不出去的原因收起來；停一秒就存（新開的這時才開成草稿）
    write.addEventListener('input', (event) => [event.target].filter((one) => one.name).forEach((one) => {
        one.form.dataset.kept = '1';
        one.form.dataset.dirty = '1';
        All('#wmSays', write).forEach((line) => { line.textContent = ''; });
        clearTimeout(saving);
        saving = setTimeout(Save, 1000);
    }));

    // 收件者的建議：scope 裡 fields 這幾格打字時，底下開 id 是 menu 的清單；比的是那一格裡最後一個逗號後面打的字，選了接在後面加逗號
    function Suggester(scope, fields, menu) {
        const List = () => One('#' + menu, scope);
        const Word = (field) => field.value.slice(0, field.selectionStart).split(/[,;，；]/).pop().trim().toLowerCase();
        const Shown = () => All('#' + menu + ' li:not([hidden]) .wm-person', scope);

        // 收起建議
        function Hush() {
            [List()].filter(Boolean).forEach((one) => one.classList.remove('show'));
            All(fields, scope).forEach((field) => field.setAttribute('aria-expanded', 'false'));
        }

        // 列出建議：名字或信箱含打的字、那一格還沒有的，同一個信箱只列一次，最多 8 個；貼著那一格下緣，下面放不下往上開
        function Suggest(field) {
            const list = List();
            const word = Word(field);
            const taken = field.value.toLowerCase().split(/[,;，；]/).map((one) => one.trim());
            const seen = new Set();

            All('li', list).forEach((item) => {
                const one = item.firstElementChild;
                const address = one.dataset.address.toLowerCase();
                const hit = word !== '' && seen.size < 8 && !seen.has(address) && !taken.includes(address) && address !== word && one.dataset.find.toLowerCase().includes(word);
                [address].filter(() => hit).forEach((each) => seen.add(each));
                item.hidden = !hit;
                one.classList.remove('active');
            });

            const edge = field.getBoundingClientRect();
            list.classList.toggle('show', seen.size > 0);
            list.style.left = edge.left + 'px';
            list.style.width = edge.width + 'px';
            const high = list.offsetHeight;
            list.style.top = [edge.bottom + 2, edge.top - high - 2][Number(edge.bottom + high + 2 > window.innerHeight && edge.top > high)] + 'px';
            list.dataset.field = field.id;
            field.setAttribute('aria-expanded', String(seen.size > 0));
        }

        // 選一個建議：那一格裡正在打的字換成那個信箱，後面接逗號；之後照打字的做法存草稿
        function Take(one) {
            const field = document.getElementById(List().dataset.field);
            const head = field.value.slice(0, field.selectionStart).replace(/[^,;，；]*$/, '');
            const tail = field.value.slice(field.selectionStart).replace(/^[^,;，；]*[,;，；]?\s*/, '');
            const front = head + [' ', ''][Number(head === '' || /\s$/.test(head))] + one.dataset.address + ', ';
            field.value = front + tail;
            field.setSelectionRange(front.length, front.length);
            field.focus();
            field.dispatchEvent(new Event('input', { bubbles: true }));
            Hush();
        }

        scope.addEventListener('input', (event) => [event.target].filter((one) => one.matches(fields)).forEach(Suggest));
        scope.addEventListener('focusout', (event) => [event.target].filter((one) => one.matches(fields) && !(event.relatedTarget && event.relatedTarget.closest('#' + menu))).forEach(Hush));
        scope.addEventListener('scroll', Hush, true);
        scope.addEventListener('mousedown', (event) => [event.target.closest('#' + menu + ' .wm-person')].filter(Boolean).forEach(() => event.preventDefault()));
        scope.addEventListener('click', (event) => [event.target.closest('#' + menu + ' .wm-person')].filter(Boolean).forEach(Take));

        // 建議開著時：↑ ↓ 移動亮著的那一個、Enter 選它、Esc 收起
        scope.addEventListener('keydown', (event) => [event.target].filter((one) => one.matches(fields) && One('#' + menu + '.show', scope)).forEach(() => {
            const list = Shown();
            const now = list.findIndex((one) => one.classList.contains('active'));
            const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
            [step].filter(Boolean).forEach((move) => {
                event.preventDefault();
                const next = (now + move + list.length + Number(now < 0 && move < 0)) % list.length;
                list.forEach((one, at) => one.classList.toggle('active', at === next));
                list[next].scrollIntoView({ block: 'nearest' });
            });
            [list[now]].filter((one) => one && event.key === 'Enter').forEach((one) => { event.preventDefault(); Take(one); });
            [event.key].filter((key) => key === 'Escape').forEach(() => { event.preventDefault(); Hush(); });
        }));
    }

    Suggester(write, '#wm-to, #wm-cc, #wm-bcc', 'wmSuggest');


    // 附加檔案：還沒存過的先開成草稿，再一個檔一個檔送，加不上的原因寫在「寄出」那一列下面；送完附件那一列重新要
    write.addEventListener('change', (event) => [event.target].filter((one) => one.id === 'wmPickFile').forEach((picker) => {
        const form = One('form', write);
        const says = One('#wmSays', form);
        const files = [...picker.files];

        files.reduce((before, file) => before.then(() => {
            const body = new FormData(token);
            body.set('id', At());
            body.set('file', file);
            return ask(box.dataset.attach, body).then((back) => back && back.json())
                .then((answer) => [answer].filter((one) => one && one.kind !== 'success').forEach((one) => { says.textContent = one.message; }));
        }), Made(form)).then(() => { picker.value = ''; Files(); Save(form); });
    }));

    // 「寄出」：還沒存過的先開成草稿；寄不出去的原因寫在那一列下面；寄出了換到寄件備份，右邊是剛寄的那一封
    write.addEventListener('submit', (event) => {
        event.preventDefault();
        const form = event.target;
        window.Sending(form, true, One('#wmSend', form));

        Made(form).then(() => ask(form.action, new FormData(form))).then((back) => back && back.json()).then((answer) => {
            const done = Boolean(answer) && answer.kind === 'success';
            One('#wmSays', form).textContent = [answer].filter((one) => one && !done).map((one) => one.message)[0] || '';

            [answer].filter(() => done).forEach((one) => {
                write.innerHTML = '';
                One('#wmAt').value = 'sent';
                One('#wmFind').value = '';
                See(one.id).then(Fresh).then(() => Land(One('#wmTitle', letter)));
            });
        }).finally(() => window.Sending(form, false));
    });

    // 右邊那一份是新開、還沒存過的
    const Unsaved = () => All('form [name="id"]', write).some((one) => !one.value);

    // 轉寄新開、還沒存過時移除原信的附件：記在 skip，開成草稿時那個不抄過來；附件那一列重新要
    write.addEventListener('click', (event) => [event.target.closest('[data-do="detach"]')].filter((one) => one && Unsaved()).forEach((one) => {
        const form = One('form', write);
        One('[name="skip"]', form).value += ' ' + one.dataset.id;
        Made(form).then(Files);
    }));

    // 重新整理、關掉分頁：打過字還沒送的那一份用 sendBeacon 送出去存（還沒存過的這時才開成草稿）；沒打過字的什麼都不寫
    window.addEventListener('pagehide', () => All('form[data-dirty]', write).forEach((form) => navigator.sendBeacon(box.dataset.save, new FormData(form))));

    // data-do 的按鈕（旗標、刪除、「⋯」裡的每一項、移除附件、刪除資料夾、全部標成已讀取、刪除規則）：按鈕上寫的事送給站台，做完畫面重新要
    box.addEventListener('click', (event) => [event.target.closest('[data-do]')].filter((one) => one && !(one.dataset.do === 'detach' && Unsaved())).forEach((one) => {
        const { do: what, then, ...values } = one.dataset;

        Post(box.dataset[what], values).then((done) => [done].filter(Boolean).forEach(() => {
            [what].filter((name) => name === 'detach').forEach(Files);
            [what].filter((name) => name === 'mark' || name === 'move').forEach(() => See([values.id].filter(() => then !== 'leave')[0] || '', '1').then(List));
            [what].filter((name) => name === 'unfolder').forEach(Fresh);
            [what].filter((name) => name === 'unfolder' && box.hasAttribute('data-set')).forEach(() => Rules());
            [what].filter((name) => name === 'readall').forEach(() => [At()].filter((id) => id && !letter.hidden).map((id) => See(id, '1')).concat([Fresh()]));
            [what].filter((name) => name === 'unrule').forEach(() => Rules().then(() => Back('')));
        }));
    }));

    // 每 30 秒：清單捲在最上面、這一頁在前面時，清單和信件匣重新要
    setInterval(() => [rows].filter((one) => !document.hidden && one.scrollTop === 0).forEach(Fresh), 30000);

    Fresh();
})();
