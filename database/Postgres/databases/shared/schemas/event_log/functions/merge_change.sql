-- 紀錄的規則：同一個操作對同一筆的改動併成一筆紀錄，補上是誰做的
CREATE OR REPLACE FUNCTION event_log.merge_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    entry jsonb := (NEW.message)::jsonb;
    changes jsonb;
BEGIN
    SELECT COALESCE(jsonb_agg(c.item ORDER BY c.seat), '[]'::jsonb) INTO changes
      FROM jsonb_array_elements(COALESCE(entry -> 'changes', '[]'::jsonb)) WITH ORDINALITY AS c(item, seat)
     WHERE (c.item ->> 'from') IS DISTINCT FROM (c.item ->> 'to');

    UPDATE event_log.event_log AS e
       SET target = NEW.target,
           message = jsonb_set((e.message)::jsonb, '{changes}', ((e.message)::jsonb -> 'changes') || changes)::text
     WHERE (e.type)::text = 'change' AND (e.trace_id)::text = (NEW.trace_id)::text AND entry ->> 'action' IN ('update', (e.message)::jsonb ->> 'action')
       AND (e.message)::jsonb ->> 'page' = entry ->> 'page' AND (e.message)::jsonb ->> 'no' = entry ->> 'no';
    IF FOUND OR (entry ->> 'action' = 'update' AND changes = '[]'::jsonb) THEN
        RETURN NULL;
    END IF;

    NEW.employee_no := COALESCE(NEW.employee_no, (SELECT p.employee_no FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND p.id = NULLIF(entry ->> 'account', '')::integer));
    NEW.message := ((entry - 'account') || jsonb_build_object('changes', changes))::text;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION event_log.merge_change() IS '一列 change 寫進來時：沒變的欄位拿掉；修改但沒有任何欄位改變的不記；同一個操作（trace_id）已經記過同一頁同一筆，這次是修改或同一種動作，就把這次的改動接在那一筆後面、不多一列；第一次記的補上做的人的 AD（message 的 account 是他的帳號編號，補完拿掉）。';
