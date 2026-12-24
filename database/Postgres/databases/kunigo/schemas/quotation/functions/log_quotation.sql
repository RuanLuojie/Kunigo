-- 報價單的紀錄：PM 開、改、刪一張報價單、把它給了客戶，在那一張單記一筆
CREATE OR REPLACE FUNCTION quotation.log_quotation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    line quotation.quotation := CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
    before quotation.quotation := CASE WHEN TG_OP <> 'INSERT' THEN OLD END;
    target record;
BEGIN
    SELECT r.request_no, r.subject INTO target FROM request.vw_request AS r WHERE r.id = line.request_id;
    IF line.type = 'give' THEN
        PERFORM event_log.log_change('pm', target.request_no, target.subject, 'quote', jsonb_build_array(
            jsonb_build_object('name', '報價單', 'from', '', 'to', (SELECT q.quote_no FROM quotation.vw_quotation q WHERE q.id = line.parent_id))));
        RETURN NULL;
    END IF;
    PERFORM event_log.log_change('pm', target.request_no, target.subject, 'quote_' || lower(TG_OP), (
        SELECT jsonb_build_array(
                   jsonb_build_object('name', '報價單', 'from', COALESCE(o.quote_no, ''), 'to', COALESCE(n.quote_no, '')),
                   jsonb_build_object('name', '項目', 'from', COALESCE(o.items, ''), 'to', COALESCE(n.items, '')),
                   jsonb_build_object('name', '有效期限', 'from', COALESCE(o.valid_until, ''), 'to', COALESCE(n.valid_until, '')),
                   jsonb_build_object('name', '合約範本', 'from', COALESCE(o.template, ''), 'to', COALESCE(n.template, '')))
          FROM (SELECT s.quote_no, s.valid_until::text AS valid_until, (SELECT t.name FROM contract.vw_contract t WHERE t.type IN ('template', 'removed') AND t.id = s.template_id) AS template,
                       (SELECT string_agg((e.item ->> 'name') || ' × ' || to_char((e.item ->> 'quantity')::numeric, 'FM999,999,999') || '，單價 ' || to_char((e.item ->> 'price')::numeric, 'FM999,999,999,999'), '、' ORDER BY e.n) FROM jsonb_array_elements(s.items) WITH ORDINALITY AS e(item, n)) AS items
                  FROM (SELECT (before).*) AS s) AS o
         CROSS JOIN (SELECT s.quote_no, s.valid_until::text AS valid_until, (SELECT t.name FROM contract.vw_contract t WHERE t.type IN ('template', 'removed') AND t.id = s.template_id) AS template,
                       (SELECT string_agg((e.item ->> 'name') || ' × ' || to_char((e.item ->> 'quantity')::numeric, 'FM999,999,999') || '，單價 ' || to_char((e.item ->> 'price')::numeric, 'FM999,999,999,999'), '、' ORDER BY e.n) FROM jsonb_array_elements(s.items) WITH ORDINALITY AS e(item, n)) AS items
                  FROM (SELECT (NEW).* WHERE TG_OP <> 'DELETE' UNION ALL SELECT (NULL::quotation.quotation).* WHERE TG_OP = 'DELETE') AS s) AS n));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION quotation.log_quotation() IS '登入的人自己開、改、刪一張報價單，或把它給了客戶時，在那一張單記一筆紀錄：哪一張；開、改、刪再記每一項、有效期限、合約範本各從什麼改成什麼。';
