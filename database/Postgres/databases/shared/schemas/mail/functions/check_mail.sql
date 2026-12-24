-- WebMail 的規則：人員寫進、改一列之前整理好內容，寫不進去的每一個原因一次說完
CREATE OR REPLACE FUNCTION mail.check_mail() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    address constant text := '^[^\s@]+@[^\s@]+\.[^\s@]+$';
    draft record;
    letter record;
    terms jsonb;
    acts jsonb;
    held bigint;
BEGIN
    NEW.subject := btrim(NEW.subject);

    IF TG_OP = 'UPDATE' THEN
        PERFORM public.refuse(
            CASE WHEN OLD.type <> NEW.type OR OLD.type NOT IN ('draft', 'folder', 'signature', 'rule') THEN '這一筆不能改' END,
            CASE WHEN OLD.type = 'draft' AND EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = OLD.id) THEN '這份草稿已經寄出了' END);
        NEW.mail_id := OLD.mail_id;
    END IF;

    IF NEW.type IN ('mail', 'draft') THEN
        SELECT mail.address_list(NEW.recipients), mail.address_list(NEW.cc), mail.address_list(NEW.bcc) INTO NEW.recipients, NEW.cc, NEW.bcc;
    ELSIF NEW.type = 'signature' AND TG_OP = 'INSERT' THEN
        DELETE FROM mail.mail AS s WHERE s.type = 'signature' AND s.account_id = NEW.account_id;
    END IF;

    IF NEW.type IN ('mail', 'file') THEN
        SELECT d.id INTO draft
          FROM mail.mail AS d
         WHERE d.id = NEW.mail_id AND d.type = 'draft'
           AND NOT EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = d.id);
    ELSIF NEW.type IN ('read', 'unread', 'flag', 'unflag', 'tag', 'untag', 'move') THEN
        SELECT m.type, mail.letter_box(m.id, m.type) AS box INTO letter
          FROM mail.mail AS m
         WHERE m.id = NEW.mail_id AND m.type IN ('mail', 'received') AND m.account_id = NEW.account_id;
    END IF;

    CASE
    WHEN NEW.type = 'mail' THEN
        PERFORM public.refuse(
            CASE WHEN draft.id IS NULL THEN '找不到這份草稿，重新寫一封' END,
            CASE WHEN cardinality(NEW.recipients) = 0 THEN '要填收件者' END,
            CASE WHEN EXISTS (SELECT 1 FROM unnest(NEW.recipients) AS a(one) WHERE a.one !~ address) THEN '收件者要是信箱（例：name@example.com），好幾個用逗號分開' END,
            CASE WHEN EXISTS (SELECT 1 FROM unnest(NEW.cc) AS a(one) WHERE a.one !~ address) THEN '副本要是信箱（例：name@example.com），好幾個用逗號分開' END,
            CASE WHEN EXISTS (SELECT 1 FROM unnest(NEW.bcc) AS a(one) WHERE a.one !~ address) THEN '密件副本要是信箱（例：name@example.com），好幾個用逗號分開' END,
            CASE WHEN COALESCE(NEW.subject, '') = '' THEN '要填主旨' END,
            CASE WHEN char_length(NEW.subject) > 200 THEN '主旨最多 200 個字' END,
            CASE WHEN COALESCE(mail.plain(NEW.html), '') = '' AND COALESCE(NEW.html, '') !~* '<img\y' THEN '要填內文' END);
        NEW.html := concat_ws('<div><br></div>', NEW.html, (SELECT NULLIF(l.quote_html, '') FROM mail.vw_mail AS l WHERE l.type = 'draft' AND l.id = draft.id));

    WHEN NEW.type = 'draft' THEN
        PERFORM public.refuse(
            CASE WHEN NEW.mail_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mail.mail AS m WHERE m.id = NEW.mail_id AND m.type IN ('mail', 'received')) THEN '找不到要回覆、轉寄的那封信' END);

    WHEN NEW.type = 'file' THEN
        NEW.size := octet_length(decode(COALESCE(NEW.attachments -> 0 ->> 'content', ''), 'base64'));
        SELECT COALESCE(sum(f.size), 0) INTO held FROM mail.mail AS f WHERE f.type = 'file' AND f.mail_id = NEW.mail_id;
        PERFORM public.refuse(
            CASE WHEN draft.id IS NULL THEN '找不到這份草稿' END,
            CASE WHEN NEW.size = 0 THEN '「' || COALESCE(NEW.subject, '') || '」是空的檔' END,
            CASE WHEN held + NEW.size > 20971520 THEN '附件合計最多 20MB' END);

    WHEN NEW.type IN ('read', 'unread') THEN
        PERFORM public.refuse(
            CASE WHEN COALESCE(letter.box, 'gone') = 'gone' THEN '找不到這封信' END,
            CASE WHEN letter.type <> 'received' THEN '收到的信才能標成已讀取、未讀取' END);

    WHEN NEW.type IN ('flag', 'unflag') THEN
        PERFORM public.refuse(CASE WHEN COALESCE(letter.box, 'gone') = 'gone' THEN '找不到這封信' END);

    WHEN NEW.type IN ('tag', 'untag') THEN
        PERFORM public.refuse(
            CASE WHEN COALESCE(letter.box, 'gone') = 'gone' THEN '找不到這封信' END,
            CASE WHEN NOT EXISTS (SELECT 1 FROM mail.vw_mail AS t WHERE t.type = 'tag' AND t.tag = NEW.outcome) THEN '沒有這種分類' END);

    WHEN NEW.type = 'move' THEN
        PERFORM public.refuse(
            CASE WHEN COALESCE(letter.box, 'gone') = 'gone' THEN '找不到這封信' END,
            CASE WHEN NEW.box = 'gone' AND letter.box NOT IN ('deleted', 'gone') THEN '在刪除的郵件裡的信才能永久刪除' END,
            CASE WHEN NEW.box IS DISTINCT FROM 'gone' AND NOT EXISTS (SELECT 1 FROM mail.vw_mail AS b WHERE b.type = 'box' AND b.movable AND b.box = NEW.box) THEN '找不到這個信件匣' END);

    WHEN NEW.type = 'folder' THEN
        PERFORM public.refuse(
            CASE WHEN NEW.mail_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mail.mail AS f WHERE f.id = NEW.mail_id AND f.type = 'folder') THEN '找不到上一層資料夾' END,
            CASE WHEN char_length(COALESCE(NEW.subject, '')) NOT BETWEEN 1 AND 50 THEN '名稱要 1–50 個字' END,
            CASE WHEN EXISTS (SELECT 1 FROM mail.vw_mail AS b WHERE b.type = 'box' AND b.subject = NEW.subject AND b.id IS DISTINCT FROM NEW.id) THEN '已經有這個資料夾' END);

    WHEN NEW.type = 'signature' THEN
        PERFORM public.refuse(CASE WHEN char_length(replace(mail.plain(NEW.html), E'\n', '')) > 1000 THEN '簽名最多 1,000 個字' END);

    WHEN NEW.type = 'rule' THEN
        SELECT COALESCE(jsonb_object_agg(w.key, w.value), '{}') INTO terms
          FROM (SELECT t.key, CASE jsonb_typeof(t.value) WHEN 'string' THEN to_jsonb(btrim(t.value #>> '{}')) ELSE t.value END AS value
                  FROM jsonb_each(NEW.headers -> 'when') AS t) AS w
         WHERE w.value NOT IN ('null', 'false', '""');
        SELECT COALESCE(jsonb_object_agg(d.key, d.value), '{}') INTO acts
          FROM jsonb_each(NEW.headers -> 'then') AS d
         WHERE d.value NOT IN ('null', 'false');
        PERFORM public.refuse(
            CASE WHEN terms = '{}' THEN '至少填一個條件' END,
            CASE WHEN acts = '{}' THEN '至少勾一個動作' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_each_text(terms) AS t WHERE char_length(t.value) > 200) THEN '每個條件最多 200 個字' END,
            CASE WHEN acts ? 'move' AND NOT EXISTS (SELECT 1 FROM mail.vw_mail AS b WHERE b.type = 'box' AND b.movable AND b.box = acts ->> 'move') THEN '要選資料夾' END,
            CASE WHEN acts ? 'tag' AND NOT EXISTS (SELECT 1 FROM mail.vw_mail AS t WHERE t.type = 'tag' AND t.tag = acts ->> 'tag') THEN '要選分類' END);
        NEW.headers := jsonb_build_object('when', terms, 'then', acts);

    WHEN NEW.type = 'retry' THEN
        SELECT v.state INTO letter FROM mail.vw_mail AS v WHERE v.type = 'mail' AND v.id = NEW.mail_id;
        PERFORM public.refuse(
            CASE WHEN letter.state IS NULL THEN '找不到這封信，重新整理後再看' END,
            CASE WHEN letter.state NOT IN ('rejected', 'uncertain') THEN '只有被拒、不確定的信可以重寄' END);

    ELSE
        PERFORM public.refuse('沒有這種紀錄');
    END CASE;

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.check_mail() IS '人員寫進、改 mail 的一列之前（觸發器 mail_check；別的觸發器接著寫的、Kunigo.MailJob 寫的、mail.receive 收下的、Kunigo 排進來的信不經過）：照 type 擋下寫不進去的，每一個原因用「；」接起來。寄出的信（mail）、草稿的收件者、副本、密件副本拆成一個信箱一個元素（mail.address_list）；寄出的信內文後面空一行接上草稿的原信；新的簽名換掉原來那一份；file 照內容算大小；rule 只留填了的條件、勾了的動作；改一列時 mail_id 不變。';
