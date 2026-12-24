-- 報價單的規則：PM 開、改、給一張報價單，客戶送出申請，能不能做，做得成的補齊這一列
CREATE OR REPLACE FUNCTION quotation.check_quotation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    held record;
    sheet record;
    today date := (now() AT TIME ZONE (SELECT brand.time_zone()))::date;
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('quotation'), NEW.request_id);
    SELECT c.stage, c.order_no, c.can_give, c.quote_id, c.quote_say INTO held FROM pm.vw_pm c WHERE c.type = 'case' AND c.id = NEW.request_id::text;
    PERFORM public.refuse(CASE WHEN NOT FOUND THEN '這個案件已經不存在，重新整理後再看' END);
    SELECT q.id, q.given, q.expired, q.template_id, q.file_id INTO sheet FROM quotation.vw_quotation q WHERE q.case_id = NEW.request_id AND q.latest;

    IF NEW.type = 'sheet' THEN
        IF TG_OP = 'UPDATE' AND NEW.seen IS NOT NULL THEN
            WITH latest AS (SELECT e.item, e.item ->> 'id' AS id, e.n FROM jsonb_array_elements(OLD.items) WITH ORDINALITY AS e(item, n)),
                 seen AS (SELECT e.item, e.item ->> 'id' AS id, e.n FROM jsonb_array_elements(NEW.seen) WITH ORDINALITY AS e(item, n)),
                 sent AS (SELECT e.item, e.item ->> 'id' AS id, e.n FROM jsonb_array_elements(NEW.items) WITH ORDINALITY AS e(item, n)),
                 moved AS (SELECT array_agg(s.id ORDER BY s.n) IS DISTINCT FROM array_agg(s.id ORDER BY w.n NULLS LAST, s.n) AS yes FROM sent AS s LEFT JOIN seen AS w ON w.id = s.id),
                 whole AS (
                     SELECT CASE WHEN x.same THEN l.item ELSE s.item END AS item, s.n AS sent_n, l.n AS latest_n
                       FROM sent AS s
                       LEFT JOIN seen AS w ON w.id = s.id
                       LEFT JOIN latest AS l ON l.id = s.id
                      CROSS JOIN LATERAL (SELECT COALESCE((w.item ->> 'name', w.item ->> 'quantity', w.item ->> 'price') = (s.item ->> 'name', s.item ->> 'quantity', s.item ->> 'price'), false) AS same) AS x
                      WHERE NOT x.same OR l.id IS NOT NULL
                     UNION ALL
                     SELECT l.item, NULL, l.n FROM latest AS l WHERE NOT EXISTS (SELECT 1 FROM seen AS w WHERE w.id = l.id) AND NOT EXISTS (SELECT 1 FROM sent AS s WHERE s.id = l.id))
            SELECT COALESCE(jsonb_agg(a.item ORDER BY CASE WHEN m.yes THEN a.sent_n ELSE a.latest_n END NULLS LAST, COALESCE(a.sent_n, a.latest_n)), '[]'::jsonb) INTO NEW.items FROM whole AS a CROSS JOIN moved AS m;
        END IF;
        NEW.seen := NULL;
        PERFORM public.refuse(
            pm.stage_fault(held.stage, 'sheet', '才能開報價單'),
            CASE WHEN TG_OP = 'INSERT' AND NOT sheet.given THEN '這個案件已經有一張還沒給客戶的報價單' END,
            CASE WHEN TG_OP = 'UPDATE' AND (sheet.id IS DISTINCT FROM NEW.id OR sheet.given) THEN '已經給了客戶的報價單不能改，要改就另開一張' END,
            (SELECT string_agg(f.message, '；') FROM quotation.sheet_faults(NEW.items, NEW.valid_until, NEW.template_id) AS f));
        NEW.items := (SELECT jsonb_agg(jsonb_build_object('id', COALESCE(CASE WHEN TG_OP = 'UPDATE' THEN e.item ->> 'id' END, gen_random_uuid()::text), 'name', btrim(e.item ->> 'name', E' \t\r\n'), 'quantity', btrim(e.item ->> 'quantity'), 'price', btrim(e.item ->> 'price')) ORDER BY e.n) FROM jsonb_array_elements(NEW.items) WITH ORDINALITY AS e(item, n));
        NEW.template_id := (SELECT CASE WHEN count(*) = 1 THEN min(t.id) ELSE NEW.template_id END FROM contract.vw_contract t WHERE t.type = 'template');
        IF TG_OP = 'INSERT' THEN
            PERFORM pg_advisory_xact_lock(hashtext('quote_no'));
            SELECT 'Q-' || to_char(today, 'YYYY') || lpad(n.next, greatest(4, length(n.next)), '0') INTO NEW.quote_no
              FROM (SELECT (COALESCE(max(substr(q.quote_no, 7)::integer), 0) + 1)::text AS next FROM quotation.quotation q WHERE q.type = 'sheet' AND q.quote_no LIKE 'Q-' || to_char(today, 'YYYY') || '%') AS n;
        END IF;
    ELSIF NEW.type = 'give' THEN
        NEW.parent_id := sheet.id;
        NEW.file_id := COALESCE(sheet.file_id, (SELECT t.file_id FROM contract.vw_contract t WHERE t.type = 'template' AND t.id = sheet.template_id));
        PERFORM public.refuse(
            CASE WHEN pm.stage_fault(held.stage, 'quote') IS NOT NULL THEN pm.stage_fault(held.stage, 'quote')
                 WHEN NOT held.can_give THEN '還沒有要給客戶的報價單，先在「報價」開一張'
                 WHEN sheet.expired THEN '這張報價單過了有效期限，' || CASE WHEN sheet.given THEN '另開一張再給' ELSE '改了再給' END
                 WHEN NEW.file_id IS NULL THEN '這張報價單的合約範本已經刪了，換一份再給' END);
    ELSE
        PERFORM public.refuse(
            CASE WHEN NEW.actor_no IS NOT NULL THEN '申請由客戶在自己的網址上送出'
                 WHEN held.order_no IS NOT NULL THEN '這張報價單已經送出過申請了'
                 WHEN pm.stage_fault(held.stage, 'apply') IS NOT NULL THEN '這張報價單現在不能申請，請問給你網址的人'
                 WHEN held.quote_id IS NOT NULL AND held.quote_id <> NEW.parent_id THEN '報價單換成新的了，看過再送出'
                 WHEN held.quote_say <> '' THEN held.quote_say
                 ELSE (SELECT string_agg(f.message, '；') FROM quotation.apply_faults(sheet.file_id, NEW.answers) AS f) END);
        NEW.answers := (SELECT COALESCE(jsonb_object_agg(e.name, btrim(NEW.answers ->> e.name, E' \t\r\n')), '{}'::jsonb) FROM contract.vw_contract f CROSS JOIN LATERAL unnest(f.asks) AS e(name) WHERE f.type = 'file' AND f.id = sheet.file_id);
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION quotation.check_quotation() IS '寫進報價單、給客戶、申請之前（觸發器 quotation_check）：不能做的擋下（錯誤訊息是給使用者看的字）；做得成的補齊：報價單接上編號（Q-年份四碼流水號，每年從 0001 起算）、只有一份範本時就是那一份、每一項發一個代號、前後的空白拿掉；修改時帶了 seen（改的人打開時看到的每一項）的，只動他改過、加了、刪了、換了順序的，別人剛加的、改的還在；給客戶的填上最新那一張和範本那時的檔，同一張收回再給用第一次給的那個檔；申請只留範本要客戶填的那幾格。同一個案件的這些事一次只做一件。';
