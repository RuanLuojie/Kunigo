-- 產生合約：客戶送出申請時，把這張訂單要換上去的每一個內容定下來
CREATE OR REPLACE FUNCTION contract.make_contract(p_order integer, p_file bigint, p_sheet bigint, p_answers jsonb) RETURNS void
    LANGUAGE sql
    AS $$
    WITH facts AS (
        SELECT o.id, q.items::jsonb AS items,
               jsonb_build_object(
                   'brand', (SELECT to_jsonb(b) FROM brand.vw_brand AS b),
                   'case', to_jsonb(c),
                   'customer', (SELECT to_jsonb(b) FROM customer.vw_customer AS b WHERE b.id = c.customer_id)
                               || (SELECT jsonb_build_object('contact', k.contact, 'phone', k.phone, 'email', k.email) FROM pm.vw_pm AS k WHERE k.type = 'customer' AND k.id = c.customer_id::text),
                   'sheet', to_jsonb(q),
                   'order', to_jsonb(o) || jsonb_build_object('date', to_char(o.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD')),
                   'manager', (SELECT to_jsonb(u) FROM principal.vw_principal AS u WHERE u.type = 'user' AND u.employee_no = c.pm_no)) AS all
          FROM request.vw_request AS o
          JOIN pm.vw_pm AS c ON c.type = 'case' AND c.id = o.parent_id::text
          JOIN quotation.vw_quotation AS q ON q.type = 'sheet' AND q.id = p_sheet
         WHERE o.id = p_order
    )
    INSERT INTO contract.contract (type, request_id, parent_id, filled)
    SELECT 'contract', f.id, p_file,
           jsonb_build_object(
               'whole', (SELECT COALESCE(jsonb_object_agg(k.name, COALESCE(f.all #>> string_to_array(k.source, '.'), '')), '{}'::jsonb) FROM contract.known_fields() AS k WHERE k.kind = 'whole')
                        || COALESCE((SELECT jsonb_object_agg('客戶填：' || a.key, a.value) FROM jsonb_each(p_answers) AS a), '{}'::jsonb),
               'each', (SELECT jsonb_agg((SELECT COALESCE(jsonb_object_agg(k.name, COALESCE((e.item || jsonb_build_object('no', e.n)) #>> string_to_array(k.source, '.'), '')), '{}'::jsonb) FROM contract.known_fields() AS k WHERE k.kind = 'each') ORDER BY e.n)
                          FROM jsonb_array_elements(f.items) WITH ORDINALITY AS e(item, n)))
      FROM facts AS f;
$$;

COMMENT ON FUNCTION contract.make_contract(integer, bigint, bigint, jsonb) IS '客戶送出申請、訂單開好之後（quotation 的觸發器 quotation_order 呼叫）：照那一張報價單給客戶時的範本，把範本能用的每一個欄位照它寫的來源（公司 brand、案件 case、客戶 customer、報價單 sheet、訂單 order、負責人 manager，每一項的從那一項）拿到內容，加上客戶填的字，定下來寫成一列；之後客戶資料、公司名稱、範本再改，這一份不變。';
