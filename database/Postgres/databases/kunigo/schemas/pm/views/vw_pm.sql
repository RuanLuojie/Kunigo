-- 案件讀的資料：讓客戶、案件兩頁拿到客戶、案件、對話、樣品、需求
CREATE VIEW pm.vw_pm WITH (security_invoker = true) AS
-- 最後修改人員和時間放在最外面：查清單時只替要顯示的那幾筆算
SELECT u.*,
       ((SELECT jsonb_object_agg(p.employee_no, p.name) FROM principal.vw_principal AS p WHERE (p.type)::text = 'user') ->> CASE u.type WHEN 'customer' THEN event_log.changed_no('customer', (u.id)::text) WHEN 'case' THEN event_log.changed_no('pm', (u.no)::text) END)::character varying(100) AS changed_by,
       (CASE u.type WHEN 'customer' THEN event_log.changed_text('customer', (u.id)::text) WHEN 'case' THEN event_log.changed_text('pm', (u.no)::text) END)::character varying(16) AS changed_text,
       CASE WHEN u.type = 'customer' THEN customer.budget_end(u.budget, false) END AS budget_low,
       CASE WHEN u.type = 'customer' THEN customer.budget_end(u.budget, true) END AS budget_high
  FROM (
 SELECT (CASE WHEN rm.id IS NULL THEN 'customer' ELSE 'removed' END)::character varying(20) AS type,
        (c.id)::character varying(64) AS id,
        (c.name)::character varying(255) AS name,
        (COALESCE(c.source, ''))::character varying(20) AS source,
        (COALESCE(c.want, ''))::character varying(100) AS want,
        (COALESCE(c.budget, ''))::character varying(50) AS budget,
        (COALESCE(k.name, ''))::character varying(100) AS contact,
        (COALESCE(k.phone, ''))::character varying(30) AS phone,
        (COALESCE(k.email, ''))::character varying(255) AS email,
        (COALESCE(c.platform_no, ''))::character varying(100) AS platform_no,
        (COALESCE(c.note, ''))::text AS note,
        (cs.kind)::character varying(20) AS kind,
        (cs.open)::boolean AS open,
        (cs.cases_text)::text AS cases_text,
        (to_char(c.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS found_text,
        (to_jsonb(c))::text AS row_text,
        (CASE WHEN k.id IS NOT NULL THEN to_jsonb(k) END)::text AS contact_text,
        (COALESCE(k.id, c.id))::integer AS party_id,
        (rm.id)::bigint AS removed_id,
        (public.can_undo(rm.created_at))::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (cs.case_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (NULL)::character varying(100) AS who,
        (NULL)::character varying(1) AS letter,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (rm.actor_no)::character varying(40) AS actor_no,
        (-(extract(epoch FROM COALESCE(rm.created_at, c.created_at)) * 1000000)::bigint)::bigint AS "position",
        (COALESCE(rm.created_at, c.created_at))::timestamp with time zone AS created_at
   FROM customer.vw_customer c
   LEFT JOIN LATERAL (SELECT p.* FROM customer.vw_customer p WHERE p.type = 'person' AND p.parent_id = c.id ORDER BY p.is_primary DESC, p.id LIMIT 1) k ON true
   LEFT JOIN LATERAL (SELECT m.id, m.actor_no, m.created_at FROM pm.pm m WHERE m.type = 'remove' AND m.customer_id = c.id ORDER BY m.id DESC LIMIT 1) rm ON true
   CROSS JOIN LATERAL (
        SELECT max(r.id) AS case_id,
               CASE WHEN count(*) FILTER (WHERE r.type = 'O') >= 2 THEN 'PA' ELSE 'PPA' END AS kind,
               COALESCE(bool_or(r.type = 'T' AND NOT EXISTS (SELECT 1 FROM request.vw_request o WHERE o.type = 'O' AND o.parent_id = r.id) AND NOT EXISTS (SELECT 1 FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'cancel' AND x.id > COALESCE((SELECT max(y.id) FROM pm.pm y WHERE y.request_id = r.id AND y.type = 'resume'), 0))), false) AS open,
               COALESCE(string_agg(r.request_no || ' ' || r.subject, '、' ORDER BY r.id), '還沒有') AS cases_text
          FROM request.vw_request r
         WHERE r.type IN ('T', 'O') AND r.party_id IN (SELECT p.id FROM customer.vw_customer p WHERE p.id = c.id OR p.parent_id = c.id)
       ) cs
  WHERE c.type = 'company'
UNION ALL
 SELECT (seen.type)::character varying(20) AS type,
        (COALESCE(qs.id, r.id))::character varying(64) AS id,
        (NULL)::character varying(255) AS name,
        (COALESCE(c.source, ''))::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (COALESCE(CASE WHEN p.type = 'person' THEN p.name END, k.name, ''))::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (ev.turn_id)::bigint AS removed_id,
        (public.can_undo(ev.turn_at))::boolean AS undo,
        (r.request_no)::character varying(30) AS no,
        (COALESCE(c.name, ''))::character varying(100) AS customer,
        (c.id)::integer AS customer_id,
        (r.subject)::text AS subject,
        (st.stage)::character varying(20) AS stage,
        (st.name)::character varying(20) AS stage_text,
        (COALESCE((SELECT x.body FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'chat' AND x.actor_no <> COALESCE(w.pm_no, '') ORDER BY x.id DESC LIMIT 1), ''))::text AS progress_text,
        (pl.id IS NOT NULL)::boolean AS plan,
        (pl.id)::bigint AS plan_id,
        (to_char(GREATEST(r.updated_at, ev.last_at, ls.created_at, q.given_at) AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS last_text,
        (CASE WHEN ev.put_id > COALESCE(ev.sample_id, 0) THEN to_char(ev.put_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || ' 放上來，還沒給客戶' ELSE COALESCE('第 ' || vs.given || ' 版，' || to_char(ev.sample_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || ' 給了客戶', '還沒有') END)::text AS sample_text,
        (COALESCE(q.quote_no || '，' || q.given_text || ' 給的', '還沒給'))::text AS quote_text,
        (CASE WHEN seen.type = 'quote' THEN qs.quote_no ELSE q.quote_no END)::character varying(30) AS quote_no,
        (COALESCE(ls.applied_text || ' 送出，訂單 ' || od.request_no, '還沒申請'))::text AS apply_text,
        (COALESCE((SELECT x.name FROM contract.vw_contract x WHERE x.type = 'contract' AND x.case_id = r.id), '還沒有'))::text AS contract_text,
        (od.request_no)::character varying(30) AS order_no,
        (CASE WHEN NOT ev.cancelled AND od.request_no IS NOT NULL OR 'apply' = ANY (st.acts) AND ls.given THEN ls.id END)::bigint AS quote_id,
        (CASE WHEN 'apply' = ANY (st.acts) THEN CASE WHEN NOT ls.given THEN '報價單正在修改，好了會出現在這裡' WHEN ls.expired THEN '這張報價單過期了，請跟給你網址的人要新的' ELSE '' END END)::character varying(100) AS quote_say,
        (CASE WHEN 'sheet' = ANY (st.acts) THEN CASE WHEN ls.id IS NULL THEN '開報價單' WHEN ls.given THEN '另開一張' END END)::character varying(20) AS quote_new,
        (CASE WHEN seen.type = 'quote' THEN qs.items WHEN 'sheet' = ANY (st.acts) THEN (COALESCE((ls.items)::jsonb, jsonb_build_array(jsonb_build_object('name', r.subject, 'quantity', '1', 'price', ''))))::text END)::text AS items,
        (CASE WHEN seen.type = 'quote' THEN qs.valid_text WHEN 'sheet' = ANY (st.acts) THEN CASE WHEN ls.expired IS NOT FALSE THEN to_char(now() AT TIME ZONE (SELECT brand.time_zone()) + interval '30 days', 'YYYY-MM-DD') ELSE ls.valid_text END END)::character varying(10) AS valid_text,
        (CASE WHEN seen.type = 'quote' THEN qs.template_id WHEN 'sheet' = ANY (st.acts) THEN (SELECT x.id FROM contract.vw_contract x WHERE x.type = 'template' AND x.id = ls.template_id) END)::bigint AS template_id,
        (gv.can_give)::boolean AS can_give,
        ((SELECT x.name FROM contract.vw_contract x WHERE x.type IN ('template', 'removed') AND x.id = qs.template_id))::character varying(255) AS template_name,
        (qs.total_text)::character varying(30) AS total_text,
        (CASE WHEN seen.type = 'quote' THEN COALESCE(qs.given_text, '還沒給') END)::character varying(16) AS given_text,
        (qs.applied_text)::character varying(16) AS applied_text,
        (qs.answers)::text AS answers,
        (CASE WHEN qs.applied_at IS NOT NULL THEN (SELECT x.id FROM contract.vw_contract x WHERE x.type = 'contract' AND x.case_id = r.id) END)::bigint AS contract_id,
        (CASE WHEN seen.type <> 'quote' THEN NULL WHEN qs.applied_at IS NOT NULL THEN '已申請' WHEN NOT qs.given THEN '還沒給' WHEN NOT qs.latest THEN '換成新的' WHEN ev.cancelled THEN '案件取消了'
              WHEN qs.expired THEN '過期' WHEN 'apply' = ANY (st.acts) THEN '等客戶申請' ELSE '收回了' END)::character varying(20) AS state_text,
        (NOT qs.given AND 'sheet' = ANY (st.acts))::boolean AS can_edit,
        (NOT qs.given)::boolean AS can_drop,
        (COALESCE((SELECT string_agg(d.name, '、' ORDER BY d.name) FROM (SELECT DISTINCT COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (x.actor_no)::text), x.actor_no, '') AS name FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'chat' AND x.actor_no <> COALESCE(w.pm_no, '')) d), '還沒有'))::text AS dev_name,
        (tk.talk_text)::text AS talk_text,
        (w.pm_no)::character varying(40) AS pm_no,
        (CASE WHEN seen.type = 'quote' THEN r.id END)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (NULL)::character varying(100) AS who,
        (NULL)::character varying(1) AS letter,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (nw.fresh)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (vs.given)::integer AS version,
        (vs.given > 0)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (COALESCE(d.look_text, '還沒看過'))::text AS look_text,
        (COALESCE(d.agree_text, '還沒確認'))::text AS agree_text,
        (CASE WHEN vs.given > 0 THEN st.back ELSE st.first END)::character varying(20) AS back_to,
        ('answer' = ANY (st.acts))::boolean AS before_quote,
        (NOT seen.us AND 'answer' = ANY (st.acts) AND vs.given > 0 AND d.version IS DISTINCT FROM vs.given)::boolean AS can_agree,
        (NOT seen.us AND 'answer' = ANY (st.acts) AND d.version = vs.given)::boolean AS can_cancel,
        (CASE WHEN gv.can_give THEN st.acts ELSE array_remove(st.acts, 'quote') END)::text[] AS acts,
        (seen.key)::character varying(64) AS key,
        (NULL)::character varying(40) AS actor_no,
        (COALESCE(qs."position", -(extract(epoch FROM date_trunc('minute', GREATEST(r.updated_at, ev.last_at, ls.created_at, q.given_at))))::bigint))::bigint AS "position",
        (r.created_at)::timestamp with time zone AS created_at
   FROM request.vw_request r
   LEFT JOIN customer.vw_customer p ON p.id = r.party_id
   LEFT JOIN customer.vw_customer c ON c.id = COALESCE(p.parent_id, p.id)
   LEFT JOIN LATERAL (SELECT o.name FROM customer.vw_customer o WHERE o.type = 'person' AND o.parent_id = c.id ORDER BY o.is_primary DESC, o.id LIMIT 1) k ON true
   CROSS JOIN LATERAL (SELECT COALESCE(r.owner_no, (SELECT x.actor_no FROM pm.pm x WHERE x.request_id = r.id AND x.type IN ('sample', 'chat') AND x.actor_no IS NOT NULL ORDER BY x.id LIMIT 1)) AS pm_no OFFSET 0) w
   LEFT JOIN LATERAL (SELECT x.id, x.body, x.created_at FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'back' ORDER BY x.id DESC LIMIT 1) bk ON true
   CROSS JOIN LATERAL (
        SELECT max(x.created_at) FILTER (WHERE x.type = 'sample') AS sample_at,
               max(x.created_at) FILTER (WHERE x.type = 'sample_put') AS put_at,
               max(x.id) FILTER (WHERE x.type = 'sample') AS sample_id,
               max(x.id) FILTER (WHERE x.type = 'sample_put') AS put_id,
               max(x.id) FILTER (WHERE x.type = 'sample_put' AND x.id > COALESCE(bk.id, 0)) AS put_live,
               max(x.id) FILTER (WHERE x.type = 'sample' AND x.id > COALESCE(bk.id, 0)) AS sample_live,
               COALESCE(max(x.id) FILTER (WHERE x.type = 'cancel') > COALESCE(max(x.id) FILTER (WHERE x.type = 'resume'), 0), false) AS cancelled,
               array_agg(DISTINCT x.type::text) FILTER (WHERE x.id > COALESCE(bk.id, 0) AND x.type NOT IN ('sample_put', 'sample', 'cancel')) AS facts,
               max(x.id) FILTER (WHERE x.type IN ('back', 'cancel', 'resume')) AS turn_id,
               max(x.created_at) FILTER (WHERE x.type IN ('back', 'cancel', 'resume')) AS turn_at,
               max(x.created_at) FILTER (WHERE x.type <> 'seen') AS last_at
          FROM pm.pm x WHERE x.request_id = r.id
       ) ev
   CROSS JOIN LATERAL (SELECT (count(DISTINCT COALESCE(x.parent_id, x.id)))::integer AS given FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'sample_put' AND x.id < ev.sample_id) vs
   LEFT JOIN LATERAL (SELECT b.look_text, b.agree_text, b.version FROM design.vw_design b WHERE b.type = 'book' AND b.case_id = r.id) d ON true
   LEFT JOIN LATERAL (SELECT o.request_no FROM request.vw_request o WHERE o.type = 'O' AND o.parent_id = r.id) od ON true
   LEFT JOIN LATERAL (SELECT s.* FROM quotation.vw_quotation s WHERE s.case_id = r.id AND s.latest) ls ON true
   LEFT JOIN LATERAL (SELECT s.quote_no, s.given_text, s.given_at FROM quotation.vw_quotation s WHERE s.case_id = r.id AND (bk.id IS NULL OR s.given_at > bk.created_at) ORDER BY s.given_at DESC NULLS LAST LIMIT 1) q ON q.given_at IS NOT NULL
   LEFT JOIN LATERAL (SELECT x.id FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'file' AND lower(x.name) = 'plan.md' ORDER BY x.id DESC LIMIT 1) pl ON true
   CROSS JOIN LATERAL (
        SELECT array_remove(ev.facts || ARRAY[
                   CASE WHEN ev.cancelled THEN 'cancel' END,
                   CASE WHEN od.request_no IS NOT NULL THEN 'order' END,
                   CASE WHEN q.given_at IS NOT NULL THEN 'quote' END,
                   CASE WHEN ev.put_live > COALESCE(ev.sample_id, 0) THEN 'put'
                        WHEN d.version = vs.given AND (bk.id IS NULL OR EXISTS (SELECT 1 FROM design.vw_design a WHERE a.type = 'agree' AND a.case_id = r.id AND a.created_at > bk.created_at)) THEN 'agree'
                        WHEN ev.sample_live IS NOT NULL THEN 'sample' END], NULL) AS list
       ) fa
   CROSS JOIN LATERAL (
        SELECT s.body AS stage, s.name, s.rule ->> 'back' AS back, COALESCE(s.rule ->> 'first', s.rule ->> 'back') AS first, ARRAY(SELECT jsonb_array_elements_text(s.rule -> 'acts')) AS acts
          FROM pm.pm s
         WHERE s.type = 'stage'
         ORDER BY CASE WHEN s.rule ->> 'when' = ANY (fa.list) THEN s.size END DESC NULLS LAST, (s.body = bk.body) DESC NULLS LAST, s.size
         LIMIT 1 OFFSET 0
       ) st
   CROSS JOIN LATERAL (SELECT 'sheet' = ANY (st.acts) AND ls.id IS NOT NULL AND ('apply' <> ALL (st.acts) OR NOT ls.given) AS can_give) gv
   CROSS JOIN LATERAL (
        SELECT (count(*))::integer AS fresh
          FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'chat'
           AND x.id > COALESCE((SELECT max(s.parent_id) FROM pm.pm s WHERE s.request_id = r.id AND s.type = 'seen' AND s.account_id = NULLIF(current_setting('app.account_id', true), '')::int), 0)
           AND NOT EXISTS (SELECT 1 FROM design.vw_design g WHERE g.type IN ('note', 'reply') AND g.case_id = x.request_id AND g.id = (x.design_id)::text AND g.gone)
       ) nw
   CROSS JOIN LATERAL (
        SELECT COALESCE(string_agg(to_char(t.at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || ' ' || t.who || '（' || t.channel || '）：' || t.said, E'\n' ORDER BY t.at DESC), '還沒有') AS talk_text
          FROM (
                SELECT r.created_at AS at, COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (r.owner_no)::text), r.owner_no, '') AS who, '後台' AS channel, '開新案件' AS said
                UNION ALL
                SELECT x.created_at, COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (x.actor_no)::text), x.actor_no, ''), '後台',
                       '樣品第 ' || (SELECT count(DISTINCT COALESCE(y.parent_id, y.id)) FROM pm.pm y WHERE y.request_id = r.id AND y.type = 'sample_put' AND y.id < x.id) || ' 版給了客戶'
                  FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'sample'
                UNION ALL
                SELECT s.given_at, COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (s.given_no)::text), s.given_no, ''), '後台', '報價給了客戶，編號 ' || s.quote_no FROM quotation.vw_quotation s WHERE s.case_id = r.id AND s.given
                UNION ALL
                SELECT s.applied_at, COALESCE(NULLIF(CASE WHEN p.type = 'person' THEN p.name END, ''), k.name, c.name, ''), '報價單', '照報價單 ' || s.quote_no || ' 送出申請，成立訂單 ' || od.request_no FROM quotation.vw_quotation s WHERE s.case_id = r.id AND s.applied_at IS NOT NULL
                UNION ALL
                SELECT a.created_at, a.who, CASE WHEN a.us THEN '後台' ELSE '樣品' END, a.body FROM design.vw_design a WHERE a.type = 'agree' AND a.case_id = r.id
               ) t
       ) tk
   CROSS JOIN LATERAL (
        SELECT 'case' AS type, NULL::character varying(64) AS key, false AS us, NULL::bigint AS sheet
        UNION ALL
        SELECT 'review', s.key, s.us, NULL FROM design.vw_design s WHERE s.type = 'seat' AND s.case_id = r.id
        UNION ALL
        SELECT 'quote', NULL, false, s.id FROM quotation.vw_quotation s WHERE s.case_id = r.id
       ) seen
   LEFT JOIN LATERAL (SELECT s.* FROM quotation.vw_quotation s WHERE s.id = seen.sheet) qs ON true
  WHERE r.type = 'T'
UNION ALL
 SELECT ('chat')::character varying(20) AS type,
        (m.id)::character varying(64) AS id,
        (NULL)::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (m.actor_no)::text), m.actor_no, m.name, ''))::character varying(100) AS who,
        (left(COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (m.actor_no)::text), m.actor_no, m.name, ''), 1))::character varying(1) AS letter,
        (to_char(m.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(m.body, '') || COALESCE(d.body, ''))::text AS body,
        (m.design_id IS NULL AND m.actor_no IS DISTINCT FROM (SELECT COALESCE(r.owner_no, (SELECT x.actor_no FROM pm.pm x WHERE x.request_id = r.id AND x.type IN ('sample', 'chat') AND x.actor_no IS NOT NULL ORDER BY x.id LIMIT 1)) FROM request.vw_request r WHERE r.id = m.request_id))::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (COALESCE(h.file_ids, '{}') || COALESCE(d.file_ids, '{}'))::text[] AS file_ids,
        (COALESCE(h.file_names, '{}') || COALESCE(d.file_names, '{}'))::text[] AS file_names,
        (COALESCE(h.file_sizes, '{}') || COALESCE(d.file_sizes, '{}'))::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text[] AS links,
        (COALESCE(h.picture_ids, '{}') || COALESCE(d.picture_ids, '{}'))::text[] AS picture_ids,
        (COALESCE(h.picture_names, '{}') || COALESCE(d.picture_names, '{}'))::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (m.actor_no)::character varying(40) AS actor_no,
        ((extract(epoch FROM m.created_at) * 1000000)::bigint)::bigint AS "position",
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
   LEFT JOIN LATERAL (SELECT v.body, v.gone, v.file_ids, v.file_names, v.file_sizes, v.picture_ids, v.picture_names FROM design.vw_design v WHERE m.design_id IS NOT NULL AND v.type IN ('note', 'reply') AND v.case_id = m.request_id AND v.id = (m.design_id)::text) d ON true
   CROSS JOIN LATERAL (SELECT array_agg(h.id::text ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_ids, array_agg(h.name ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_names, array_agg(h.size ORDER BY h.id) FILTER (WHERE NOT h.picture) AS file_sizes,
                array_agg(h.id::text ORDER BY h.id) FILTER (WHERE h.picture) AS picture_ids, array_agg(h.name ORDER BY h.id) FILTER (WHERE h.picture) AS picture_names
           FROM (SELECT f.id, f.name::text AS name, CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END AS size, lower(f.name) ~ '\.(png|jpe?g|gif|webp)$' AS picture FROM pm.pm f WHERE f.type = 'file' AND f.parent_id = m.id) h) h
  WHERE m.type = 'chat' AND d.gone IS NOT TRUE
UNION ALL
 SELECT (k.type)::character varying(20) AS type,
        (v.id)::character varying(64) AS id,
        (left(v.name, 255))::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (v.request_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (v.actor_no)::text), v.actor_no, ''))::character varying(100) AS who,
        (left(COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (v.actor_no)::text), v.actor_no, ''), 1))::character varying(1) AS letter,
        (to_char(v.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (COALESCE(v.file_ids, '{}'))::text[] AS file_ids,
        (COALESCE(v.file_names, '{}'))::text[] AS file_names,
        (COALESCE(v.file_sizes, '{}'))::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (v.no)::integer AS version,
        (v.last_id < COALESCE((SELECT max(s.id) FROM pm.pm s WHERE s.request_id = v.request_id AND s.type = 'sample'), 0))::boolean AS given,
        (COALESCE(v.links, '{}'))::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (v.actor_no)::character varying(40) AS actor_no,
        (-v.no)::bigint AS "position",
        (v.created_at)::timestamp with time zone AS created_at
   FROM (
        SELECT COALESCE(m.parent_id, m.id) AS id, m.request_id, min(m.actor_no) AS actor_no, min(m.created_at) AS created_at, max(m.id) AS last_id,
               string_agg(m.name, '、' ORDER BY m.id) AS name,
               array_agg(m.id::text ORDER BY m.id) FILTER (WHERE m.size IS NOT NULL) AS file_ids,
               array_agg(m.name::text ORDER BY m.id) FILTER (WHERE m.size IS NOT NULL) AS file_names,
               array_agg(CASE WHEN m.size >= 1048576 THEN round(m.size / 1048576.0, 1)::text || ' MB' WHEN m.size >= 1024 THEN round(m.size / 1024.0)::text || ' KB' ELSE m.size::text || ' B' END ORDER BY m.id) FILTER (WHERE m.size IS NOT NULL) AS file_sizes,
               array_agg(m.body ORDER BY m.id) FILTER (WHERE m.size IS NULL) AS links,
               row_number() OVER (PARTITION BY m.request_id ORDER BY COALESCE(m.parent_id, m.id)) AS no
          FROM pm.pm m
         WHERE m.type = 'sample_put'
         GROUP BY COALESCE(m.parent_id, m.id), m.request_id
       ) v
   CROSS JOIN LATERAL (VALUES ('version'), ('given')) k(type)
  WHERE k.type = 'version' OR v.last_id < COALESCE((SELECT max(s.id) FROM pm.pm s WHERE s.request_id = v.request_id AND s.type = 'sample'), 0)
UNION ALL
 SELECT (k.type)::character varying(20) AS type,
        (m.id)::character varying(64) AS id,
        (m.name)::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (m.parent_id)::bigint AS parent_id,
        (NULL)::character varying(100) AS who,
        (NULL)::character varying(1) AS letter,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (m.size)::integer AS size,
        (m.content)::bytea AS content,
        (m.content_type)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (m.given)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (k.key)::character varying(64) AS key,
        (NULL)::character varying(40) AS actor_no,
        (NULL::bigint)::bigint AS "position",
        (m.created_at)::timestamp with time zone AS created_at
   FROM (
        SELECT (x.id)::text AS id, x.name, x.request_id, x.parent_id, x.size, x.content, x.content_type, x.created_at,
               x.type = 'sample_put' AND (SELECT max(y.id) FROM pm.pm y WHERE y.request_id = x.request_id AND y.type = 'sample_put' AND COALESCE(y.parent_id, y.id) = COALESCE(x.parent_id, x.id)) < COALESCE((SELECT max(y.id) FROM pm.pm y WHERE y.request_id = x.request_id AND y.type = 'sample'), 0) AS given
          FROM pm.pm x WHERE x.type IN ('file', 'sample_put') AND x.size IS NOT NULL
        UNION ALL
        SELECT n.id, n.name, n.case_id, (n.note_id)::bigint, octet_length(n.content), n.content, n.content_type, n.created_at, true
          FROM design.vw_design n WHERE n.type = 'file'
       ) m
   CROSS JOIN LATERAL (
        SELECT 'file' AS type, NULL::character varying(64) AS key
        UNION ALL
        SELECT 'held', s.key FROM design.vw_design s WHERE s.type = 'seat' AND s.case_id = m.request_id AND (s.us OR m.given)
       ) k(type, key)
UNION ALL
 SELECT ('need')::character varying(20) AS type,
        (m.id)::character varying(64) AS id,
        (m.name)::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (m.parent_id)::bigint AS parent_id,
        (NULL)::character varying(100) AS who,
        (NULL)::character varying(1) AS letter,
        (NULL)::character varying(16) AS at_text,
        (m.body)::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (m.size)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (NULL)::character varying(40) AS actor_no,
        (NULL::bigint)::bigint AS "position",
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
  WHERE m.type = 'need'
UNION ALL
 SELECT ('ask')::character varying(20) AS type,
        (m.id)::character varying(64) AS id,
        (NULL)::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (m.actor_no)::text), m.actor_no, ''))::character varying(100) AS who,
        (left(COALESCE(((SELECT jsonb_object_agg(u.employee_no, u.name) FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no IS NOT NULL) ->> (m.actor_no)::text), m.actor_no, ''), 1))::character varying(1) AS letter,
        (to_char(m.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(m.body, ''))::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (m.found)::text AS found,
        (COALESCE(b.names, '{}'))::text[] AS found_names,
        (COALESCE(b.purposes, '{}'))::text[] AS found_purposes,
        (COALESCE(b.lines, '{}'))::text[] AS found_lines,
        (CASE WHEN m.found IS NULL THEN '需求還在準備，這一次沒找；等一下再問一次' WHEN jsonb_array_length(m.found) = 0 THEN '找不到相關的，換一個說法再問' WHEN m.found -> 0 ->> 'sure' = 'false' THEN '不確定，最接近的 ' || jsonb_array_length(m.found) || ' 段' ELSE '相關的 ' || jsonb_array_length(m.found) || ' 段' END)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (m.actor_no)::character varying(40) AS actor_no,
        ((extract(epoch FROM m.created_at) * 1000000)::bigint)::bigint AS "position",
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
   CROSS JOIN LATERAL (
        SELECT array_agg(e.item ->> 'name' ORDER BY e.n) AS names, array_agg(e.item ->> 'purpose' ORDER BY e.n) AS purposes,
               array_agg(COALESCE((SELECT string_agg(l.line ->> 'text', E'\n' ORDER BY l.n) FROM jsonb_array_elements(e.item -> 'lines') WITH ORDINALITY AS l(line, n)), '') ORDER BY e.n) AS lines
          FROM jsonb_array_elements(COALESCE(m.found, '[]'::jsonb)) WITH ORDINALITY AS e(item, n)
       ) b
  WHERE m.type = 'ask'
UNION ALL
 SELECT ('stage')::character varying(20) AS type,
        (s.body)::character varying(64) AS id,
        (s.name)::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (s.body)::character varying(20) AS stage,
        (s.name)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (NULL)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (NULL)::character varying(100) AS who,
        (NULL)::character varying(1) AS letter,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (ARRAY(SELECT jsonb_array_elements_text(s.rule -> 'acts')))::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (NULL)::character varying(40) AS actor_no,
        (s.size)::bigint AS "position",
        (s.created_at)::timestamp with time zone AS created_at
   FROM pm.pm s
  WHERE s.type = 'stage'
UNION ALL
 SELECT ('fresh')::character varying(20) AS type,
        ('0')::character varying(64) AS id,
        (NULL)::character varying(255) AS name,
        (NULL)::character varying(20) AS source,
        (NULL)::character varying(100) AS want,
        (NULL)::character varying(50) AS budget,
        (NULL)::character varying(100) AS contact,
        (NULL)::character varying(30) AS phone,
        (NULL)::character varying(255) AS email,
        (NULL)::character varying(100) AS platform_no,
        (NULL)::text AS note,
        (NULL)::character varying(20) AS kind,
        (NULL)::boolean AS open,
        (NULL)::text AS cases_text,
        (NULL)::character varying(16) AS found_text,
        (NULL)::text AS row_text,
        (NULL)::text AS contact_text,
        (NULL)::integer AS party_id,
        (NULL)::bigint AS removed_id,
        (NULL)::boolean AS undo,
        (NULL)::character varying(30) AS no,
        (NULL)::character varying(100) AS customer,
        (NULL)::integer AS customer_id,
        (NULL)::text AS subject,
        (NULL)::character varying(20) AS stage,
        (NULL)::character varying(20) AS stage_text,
        (NULL)::text AS progress_text,
        (NULL)::boolean AS plan,
        (NULL)::bigint AS plan_id,
        (NULL)::character varying(16) AS last_text,
        (NULL)::text AS sample_text,
        (NULL)::text AS quote_text,
        (NULL)::character varying(30) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::character varying(30) AS order_no,
        (NULL)::bigint AS quote_id,
        (NULL)::character varying(100) AS quote_say,
        (NULL)::character varying(20) AS quote_new,
        (NULL)::text AS items,
        (NULL)::character varying(10) AS valid_text,
        (NULL)::bigint AS template_id,
        (NULL)::boolean AS can_give,
        (NULL)::character varying(255) AS template_name,
        (NULL)::character varying(30) AS total_text,
        (NULL)::character varying(16) AS given_text,
        (NULL)::character varying(16) AS applied_text,
        (NULL)::text AS answers,
        (NULL)::bigint AS contract_id,
        (NULL)::character varying(20) AS state_text,
        (NULL)::boolean AS can_edit,
        (NULL)::boolean AS can_drop,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (NULL)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (NULL)::character varying(100) AS who,
        (NULL)::character varying(1) AS letter,
        (NULL)::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (count(*))::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text[] AS file_ids,
        (NULL)::text[] AS file_names,
        (NULL)::text[] AS file_sizes,
        (NULL)::text AS found,
        (NULL)::text[] AS found_names,
        (NULL)::text[] AS found_purposes,
        (NULL)::text[] AS found_lines,
        (NULL)::text AS found_say,
        (NULL)::text AS hint,
        (NULL)::text AS empty_text,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text[] AS links,
        (NULL)::text[] AS picture_ids,
        (NULL)::text[] AS picture_names,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(20) AS back_to,
        (NULL)::boolean AS before_quote,
        (NULL)::boolean AS can_agree,
        (NULL)::boolean AS can_cancel,
        (NULL)::text[] AS acts,
        (NULL)::character varying(64) AS key,
        (NULL)::character varying(40) AS actor_no,
        (NULL::bigint)::bigint AS "position",
        (now())::timestamp with time zone AS created_at
   FROM (
        SELECT x.request_id
          FROM pm.pm x
         WHERE x.type = 'chat'
           AND NOT EXISTS (SELECT 1 FROM design.vw_design g WHERE g.type IN ('note', 'reply') AND g.case_id = x.request_id AND g.id = (x.design_id)::text AND g.gone)
         GROUP BY x.request_id
        HAVING max(x.id) > COALESCE((SELECT max(s.parent_id) FROM pm.pm s WHERE s.request_id = x.request_id AND s.type = 'seen' AND s.account_id = NULLIF(current_setting('app.account_id', true), '')::int), 0)
       ) f
  ) AS u;

COMMENT ON VIEW pm.vw_pm IS 'PM 的頁要讀的每一列：客戶（customer、removed）、案件（case）、跟開發的對話（chat、file）、樣品（sample_put、version、given）、需求（need、ask），以 type 區分。';

COMMENT ON COLUMN pm.vw_pm.type IS 'customer＝客戶清單的一列；removed＝刪掉的客戶；case＝案件清單的一列；review＝樣品確認的一個代號（vw_design 的 seat）看的那一個案件，欄位跟 case 一樣；quote＝一張報價單，案件的欄位跟 case 一樣；chat＝跟開發的對話的一則；version＝一版樣品；given＝給過客戶的一版樣品（客戶在 Design 看得到的），欄位跟 version 一樣；file＝能下載的一個檔：對話裡的、樣品的、樣品確認的留言附的；held＝樣品確認的一個代號下載得到的一個檔：同一個案件的，公司的人是每一個，客戶是給過他的樣品和留言附的；need＝需求的一行；ask＝問過的一次需求；fresh＝登入的人有新訊息的案件有幾個，永遠一列；stage＝案件的一個階段。';

COMMENT ON COLUMN pm.vw_pm.id IS '[customer][removed] 那一家客戶的編號。[case][review] 那一張單的編號。[quote] 那一張報價單的編號：vw_quotation 的 id。[chat][need][ask] pm 那一列的編號。[file][held] 下載用的編號：pm 那一列的編號，留言附的前面有 note-。[version] 那一版的編號：放的時候在對話裡寫的那一則。';

COMMENT ON COLUMN pm.vw_pm.name IS '[customer][removed] 客戶的名稱。[file][held] 檔名。[need] 這一行在哪一段：那一段的名稱。';

COMMENT ON COLUMN pm.vw_pm.source IS '[customer][case] 客戶從哪裡來。';

COMMENT ON COLUMN pm.vw_pm.want IS '[customer] 想做的項目。';

COMMENT ON COLUMN pm.vw_pm.budget IS '[customer] 預算。';

COMMENT ON COLUMN pm.vw_pm.contact IS '[customer] 聯絡人：主要聯絡人，沒指定是最早建的那一位。[case] 提這張單的那個人，單掛在客戶上時是客戶的聯絡人。';

COMMENT ON COLUMN pm.vw_pm.phone IS '[customer] 聯絡人的電話。';

COMMENT ON COLUMN pm.vw_pm.email IS '[customer] 聯絡人的信箱。';

COMMENT ON COLUMN pm.vw_pm.platform_no IS '[customer] 平台案件編號。';

COMMENT ON COLUMN pm.vw_pm.note IS '[customer] 備註。';

COMMENT ON COLUMN pm.vw_pm.kind IS '[customer][removed] 客戶的種類，照這個客戶和底下聯絡人的訂單（O）有幾張算：兩張以上是 PA（客戶），其他是 PPA（潛在客戶）。';

COMMENT ON COLUMN pm.vw_pm.open IS '[customer] 有沒有還沒結案的洽詢；有的話不能再開一張。pm.need_find 查出來的那一列是現在能不能問需求。';

COMMENT ON COLUMN pm.vw_pm.cases_text IS '[customer] 這家客戶的每一張單：單號和主旨，用頓號隔開；沒有時寫「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.found_text IS '[customer] 建立的時間，公司設定的時區，2026-12-14 14:30 的格式。';

COMMENT ON COLUMN pm.vw_pm.row_text IS '[customer][removed] customer 裡客戶那一列的原值（JSON）；改客戶時整列帶回去。';

COMMENT ON COLUMN pm.vw_pm.contact_text IS '[customer] customer 裡聯絡人那一列的原值（JSON）；沒有聯絡人是空的。';

COMMENT ON COLUMN pm.vw_pm.party_id IS '[customer] 開洽詢時單掛在誰身上：聯絡人，沒有聯絡人是客戶自己。';

COMMENT ON COLUMN pm.vw_pm.removed_id IS '[removed] 刪除的那一列在 pm 的編號；把它刪掉就是復原。[case] 最近一次退回上一階段、取消這張單（back、cancel、resume）在 pm 的編號；把它刪掉就是復原。';

COMMENT ON COLUMN pm.vw_pm.undo IS '[removed] 還能不能復原：刪掉還在時間內（public.can_undo）。[case] removed_id 那一列還在時間內。';

COMMENT ON COLUMN pm.vw_pm.no IS '[case] 單號。';

COMMENT ON COLUMN pm.vw_pm.customer IS '[case] 客戶的名稱。';

COMMENT ON COLUMN pm.vw_pm.customer_id IS '[case] 客戶的編號。';

COMMENT ON COLUMN pm.vw_pm.subject IS '[case] 主旨。';

COMMENT ON COLUMN pm.vw_pm.stage IS '[case][stage] 走到哪一步：pm 的 stage 那幾列其中一列的代碼，怎麼算照那一列的 rule。最近一次退回上一階段之前的給樣品、放樣品、報價、客戶確認不算，沒有之後的就是退回時寫的那一格。';

COMMENT ON COLUMN pm.vw_pm.stage_text IS '[case][stage] stage 在畫面上的字。';

COMMENT ON COLUMN pm.vw_pm.progress_text IS '[case] 開發進度：開發的人在對話裡最新回的那一則；還沒回是空字串。';

COMMENT ON COLUMN pm.vw_pm.plan IS '[case] 有沒有需求。';

COMMENT ON COLUMN pm.vw_pm.plan_id IS '[case] 現在的需求是哪一個檔：對話裡最新的 PLAN.md 那一列；沒有是空的。';

COMMENT ON COLUMN pm.vw_pm.last_text IS '[case] 最近一次有動靜的時間，公司設定的時區。';

COMMENT ON COLUMN pm.vw_pm.sample_text IS '[case] 樣品走到哪裡：「還沒有」「<時間> 放上來，還沒給客戶」「第 N 版，<時間> 給了客戶」。';

COMMENT ON COLUMN pm.vw_pm.quote_text IS '[case] 報價給了沒：「<報價單編號>，<時間> 給的」或「還沒給」。';

COMMENT ON COLUMN pm.vw_pm.quote_no IS '[case] 現在給了客戶的那一張報價單的編號；還沒給是空的。[quote] 那一張的編號。';

COMMENT ON COLUMN pm.vw_pm.apply_text IS '[case] 申請表單送出了沒：「<時間> 送出，訂單 <訂單編號>」或「還沒申請」。';

COMMENT ON COLUMN pm.vw_pm.contract_text IS '[case] 合約：產生的那一份的檔名，或「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.order_no IS '[case] 訂單編號；還沒成為訂單是空的。';

COMMENT ON COLUMN pm.vw_pm.quote_id IS '[case][review] 客戶現在看得到哪一張報價單：vw_quotation 的 id；沒有看得到的是空的，公司的人的代號也是空的。';

COMMENT ON COLUMN pm.vw_pm.quote_say IS '[case][review] 階段是已報價時，客戶現在不能申請的原因；能申請是空字串，公司的人的代號是空的。';

COMMENT ON COLUMN pm.vw_pm.quote_new IS '[case] 現在能開一張報價單時，按鈕上的字：第一張是「開報價單」，之後是「另開一張」；不能開是空的。';

COMMENT ON COLUMN pm.vw_pm.items IS '[quote] 那一張的每一項，JSON 陣列：名稱、數量、單價和寫成字的數量、單價、小計。[case] 開報價單時先帶的每一項；第一張是案件的項目名稱、數量 1，之後照前一張；不能開是空的。';
COMMENT ON COLUMN pm.vw_pm.valid_text IS '[quote] 那一張的有效期限。[case] 開報價單時先帶的有效期限：照前一張，第一張、前一張過期了的是 30 天後；不能開是空的。';
COMMENT ON COLUMN pm.vw_pm.template_id IS '[quote] 那一張用哪一份合約範本。[case] 開報價單時先帶的合約範本：照前一張，範本刪了、第一張是空的。';

COMMENT ON COLUMN pm.vw_pm.can_give IS '[case] 現在能不能按「報價已給客戶」：有一張客戶還看不到的報價單。';

COMMENT ON COLUMN pm.vw_pm.template_name IS '[quote] 合約範本的名稱，刪掉的也寫。';
COMMENT ON COLUMN pm.vw_pm.total_text IS '[quote] 合計，三位一個逗號。';
COMMENT ON COLUMN pm.vw_pm.given_text IS '[quote] 什麼時候給客戶的，公司設定的時區；沒給寫「還沒給」。';
COMMENT ON COLUMN pm.vw_pm.applied_text IS '[quote] 客戶什麼時候送出申請的；沒有是空的。';
COMMENT ON COLUMN pm.vw_pm.answers IS '[quote] 客戶在申請表單填的，JSON 陣列：每一格的名稱 name、填的字 value；沒送出是空的。';
COMMENT ON COLUMN pm.vw_pm.contract_id IS '[quote] 申請之後產生的合約：vw_contract 的 contract 那一列；沒有是空的。';
COMMENT ON COLUMN pm.vw_pm.state_text IS '[quote] 現在怎樣：還沒給、等客戶申請、過期、收回了、換成新的、案件取消了、已申請。';
COMMENT ON COLUMN pm.vw_pm.can_edit IS '[quote] 能不能改：還沒給客戶，而且案件的階段是客戶確認了、已報價。';
COMMENT ON COLUMN pm.vw_pm.can_drop IS '[quote] 能不能刪：還沒給客戶。';

COMMENT ON COLUMN pm.vw_pm.acts IS '[case] 現在的階段能做的動作，照 pm 的 stage 那一列；沒有客戶還看不到的報價單時沒有 quote。[stage] 這個階段能做的動作。';

COMMENT ON COLUMN pm.vw_pm.dev_name IS '[case] 開發的人：在對話裡回過的人，用頓號隔開；沒有時寫「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.talk_text IS '[case] 客戶往來紀錄，一則一行，新的在上面：時間、誰（管道）：內容；沒有時寫「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.pm_no IS '[case] 這張單的 PM：負責的人；沒指定時是第一個在這張單給樣品、給報價或寫對話的人。';

COMMENT ON COLUMN pm.vw_pm.case_id IS '[chat][version][file][need][ask][quote] 哪一張單；[customer] 他最新的那一張單，一張都沒有是空的。';

COMMENT ON COLUMN pm.vw_pm.parent_id IS '[file] 在哪一則對話或留言裡。[need] 從哪一個檔拆出來的。';

COMMENT ON COLUMN pm.vw_pm.who IS '[chat][version][ask] 誰：人員的姓名；客戶在樣品寫的是他填的名字。';

COMMENT ON COLUMN pm.vw_pm.letter IS '[chat][version][ask] 頭像上的字：姓名的第一個字。';

COMMENT ON COLUMN pm.vw_pm.at_text IS '[chat][version][ask] 時間，公司設定的時區。';

COMMENT ON COLUMN pm.vw_pm.body IS '[chat] 說的話。[need] 這一行的原文。[ask] 問的那一句。';

COMMENT ON COLUMN pm.vw_pm.dev IS '[chat] 是不是開發的人說的：不是這張單的 PM 說的就是，客戶在樣品寫的不是。';

COMMENT ON COLUMN pm.vw_pm.fresh IS '[case] 對話裡有幾則登入的人還沒看過。[fresh] 有還沒看過的對話的案件有幾個。';

COMMENT ON COLUMN pm.vw_pm.size IS '[file][held] 檔案的大小，位元組。[need] 第幾行。';

COMMENT ON COLUMN pm.vw_pm.content IS '[file][held] 檔案的內容。';

COMMENT ON COLUMN pm.vw_pm.content_type IS '[file][held] 檔案的種類。';

COMMENT ON COLUMN pm.vw_pm.file_ids IS '[chat] 這一則附的檔（圖片在 picture_ids），[version][given] 這一版的檔（只有網址的是空陣列）：每一個下載用的編號。';
COMMENT ON COLUMN pm.vw_pm.file_names IS '[chat][version][given] 每一個檔的檔名，順序同 file_ids。';
COMMENT ON COLUMN pm.vw_pm.file_sizes IS '[chat][version][given] 每一個檔的大小寫成的字，順序同 file_ids。';

COMMENT ON COLUMN pm.vw_pm.found IS '[ask] 找到的那幾段，同 pm.found；需求還在準備、沒找的是空的。';
COMMENT ON COLUMN pm.vw_pm.found_names IS '[ask] 找到的每一段的名稱；沒有是空陣列。';
COMMENT ON COLUMN pm.vw_pm.found_purposes IS '[ask] 每一段的目的，順序同 found_names。';
COMMENT ON COLUMN pm.vw_pm.found_lines IS '[ask] 每一段相關的那幾條，一條一行，順序同 found_names。';
COMMENT ON COLUMN pm.vw_pm.hint IS 'pm.need_find 查出來的那一列才有：問需求的輸入框裡的提示。';
COMMENT ON COLUMN pm.vw_pm.empty_text IS 'pm.need_find 查出來的那一列才有：還沒問過時畫面寫的那一句。';

COMMENT ON COLUMN pm.vw_pm.found_say IS '[ask] 找到幾段寫成的字：「相關的 N 段」；沒把握、只列最接近的是「不確定，最接近的 N 段」；「找不到相關的，換一個說法再問」；需求還沒轉成向量、沒找的是「需求還在準備，這一次沒找；等一下再問一次」。';

COMMENT ON COLUMN pm.vw_pm.version IS '[version][given] 第幾版，從 1 開始。[case] 給客戶到第幾版；還沒給過是 0。';

COMMENT ON COLUMN pm.vw_pm.given IS '[version][given] 給過客戶沒有。[file][held] 客戶拿不拿得到：樣品要那一版給過客戶，留言附的都拿得到，對話裡的都拿不到。[case] 給過客戶沒有。';

COMMENT ON COLUMN pm.vw_pm.links IS '[version][given] 這一版的每一個網址；沒有是空陣列。';

COMMENT ON COLUMN pm.vw_pm.picture_ids IS '[chat] 這一則附的圖片（png、jpg、gif、webp），每一張下載用的編號。';
COMMENT ON COLUMN pm.vw_pm.picture_names IS '[chat] 每一張圖片的檔名，順序同 picture_ids。';

COMMENT ON COLUMN pm.vw_pm.look_text IS '[case] 樣品查看紀錄：看過幾次、最後什麼時候、留言幾則、幾則待修改；還沒看過寫「還沒看過」。';

COMMENT ON COLUMN pm.vw_pm.agree_text IS '[case] 客戶確認：誰、什麼時候、第幾版；沒有寫「還沒確認」。';

COMMENT ON COLUMN pm.vw_pm.back_to IS '[case] 退回上一階段退到哪一格（stage）：已報價退到客戶確認了，客戶確認了退到已給樣品，已給樣品退到樣品好了，樣品好了退到已給樣品（還沒給過樣品的退到確認中），已取消是空字串（退回取消前的階段）；確認中、訂單不能退，是空的。';

COMMENT ON COLUMN pm.vw_pm.before_quote IS '[case] 還沒報價：階段是樣品好了、已給樣品、客戶確認了。';

COMMENT ON COLUMN pm.vw_pm.can_agree IS '[case] 客戶現在能不能確認最新給的那一版：還沒報價，而且還沒確認這一版。[review] 拿這個代號的人現在能不能確認：只有客戶能。';

COMMENT ON COLUMN pm.vw_pm.can_cancel IS '[case] 客戶現在能不能取消確認：還沒報價，而且確認的就是最新給的那一版。[review] 拿這個代號的人現在能不能取消：只有客戶能。';

COMMENT ON COLUMN pm.vw_pm.key IS '[held] 哪一個代號拿得到：客戶網址裡的，或人員打開樣品確認時拿到的（design.vw_design 的 seat）。[review] 哪一個代號。';
COMMENT ON COLUMN pm.vw_pm.actor_no IS '[removed][chat][ask] 誰做的：人員的 AD。';

COMMENT ON COLUMN pm.vw_pm."position" IS '在畫面上的先後，小的在前：[customer][removed] 新建立的在前；[case][review] 最近有動靜的在前，以分鐘算；[chat][ask] 舊的在前；[version][given] 新的一版在前。';

COMMENT ON COLUMN pm.vw_pm.created_at IS '那一列建立的時刻；removed 是刪除的時刻。';

COMMENT ON COLUMN pm.vw_pm.changed_by IS '最後修改人員：最新的那一筆紀錄是誰做的；沒有紀錄是空的。';
COMMENT ON COLUMN pm.vw_pm.changed_text IS '最後修改時間：最新的那一筆紀錄是什麼時候，公司設定的時區，2026-12-14 14:30 的格式。';

COMMENT ON COLUMN pm.vw_pm.budget_low IS '[customer] 預算最少是多少元；讀不出數字是空的。';
COMMENT ON COLUMN pm.vw_pm.budget_high IS '[customer] 預算最多是多少元；讀不出數字是空的。';

GRANT SELECT ON pm.vw_pm TO kunigo;
