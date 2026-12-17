-- PM 的頁讀的唯一一支：客戶清單、案件清單、跟開發的對話、需求，各自的列以 type 併在一起。
-- 客戶是 customer 的列、案件是 request 的列，這裡加上從 pm 的列算出來的：客戶是 PA 還是 PPA、刪掉了沒、走到哪一步、開發進度、有沒有需求。
-- 需求每一行的向量在 vector 庫（embedding.vw_embedding）：寫成欄位裡的子查詢，讀的人沒要 vector、vector_model 這兩欄時不會連過去。
CREATE VIEW pm.vw_pm WITH (security_invoker = true) AS
-- 客戶清單的一列，和刪掉的客戶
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
        (to_char(c.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS found_text,
        (to_jsonb(c))::text AS row_text,
        (CASE WHEN k.id IS NOT NULL THEN to_jsonb(k) END)::text AS contact_text,
        (COALESCE(k.id, c.id))::integer AS party_id,
        (rm.id)::bigint AS removed_id,
        (rm.created_at > now() - interval '15 seconds')::boolean AS undo,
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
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
        (NULL)::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (rm.actor_no)::character varying(40) AS actor_no,
        (COALESCE(rm.created_at, c.created_at))::timestamp with time zone AS created_at
   FROM customer.vw_customer c
   LEFT JOIN LATERAL (SELECT p.* FROM customer.vw_customer p WHERE p.type = 'person' AND p.parent_id = c.id ORDER BY p.is_primary DESC, p.id LIMIT 1) k ON true
   LEFT JOIN LATERAL (SELECT m.id, m.actor_no, m.created_at FROM pm.pm m WHERE m.type = 'remove' AND m.customer_id = c.id ORDER BY m.id DESC LIMIT 1) rm ON true
   CROSS JOIN LATERAL (
        SELECT max(r.id) AS case_id,
               CASE WHEN count(*) FILTER (WHERE r.type = 'O') >= 2 THEN 'PA' ELSE 'PPA' END AS kind,
               COALESCE(bool_or(r.type = 'T' AND r.closed_at IS NULL AND NOT EXISTS (SELECT 1 FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'cancel' AND x.id > COALESCE((SELECT max(y.id) FROM pm.pm y WHERE y.request_id = r.id AND y.type = 'resume'), 0))), false) AS open,
               COALESCE(string_agg(r.request_no || ' ' || r.subject, '、' ORDER BY r.id), '還沒有') AS cases_text
          FROM request.vw_request r
         WHERE r.type IN ('T', 'O') AND r.party_id IN (SELECT p.id FROM customer.vw_customer p WHERE p.id = c.id OR p.parent_id = c.id)
       ) cs
  WHERE c.type = 'company'
UNION ALL
-- 案件清單的一列：洽詢（T）和訂單（O）
 SELECT ('case')::character varying(20) AS type,
        (r.id)::character varying(64) AS id,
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
        (ev.turn_at > now() - interval '15 seconds')::boolean AS undo,
        (r.request_no)::character varying(30) AS no,
        (COALESCE(c.name, ''))::character varying(100) AS customer,
        (c.id)::integer AS customer_id,
        (r.subject)::text AS subject,
        (st.stage)::character varying(20) AS stage,
        (CASE st.stage WHEN 'confirm' THEN '確認中' WHEN 'ready' THEN '樣品好了' WHEN 'sample' THEN '已給樣品' WHEN 'agreed' THEN '客戶確認了' WHEN 'quoted' THEN '已報價' WHEN 'cancelled' THEN '已取消' ELSE '訂單' END)::character varying(20) AS stage_text,
        (COALESCE((SELECT x.body FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'chat' AND x.design_id IS NULL AND x.actor_no IS DISTINCT FROM w.pm_no ORDER BY x.id DESC LIMIT 1), ''))::text AS progress_text,
        (pl.id IS NOT NULL)::boolean AS plan,
        (pl.id)::bigint AS plan_id,
        (to_char(GREATEST(r.updated_at, ev.last_at) AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS last_text,
        (CASE WHEN ev.put_id > COALESCE(ev.sample_id, 0) THEN to_char(ev.put_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || ' 放上來，還沒給客戶' ELSE COALESCE('第 ' || vs.given || ' 版，' || to_char(ev.sample_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || ' 給了客戶', '還沒有') END)::text AS sample_text,
        (COALESCE(q.quote_no || '，' || to_char(q.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || ' 給的', '還沒給'))::text AS quote_text,
        (q.quote_no)::character varying(20) AS quote_no,
        ('還沒申請')::text AS apply_text,
        ('還沒有')::text AS contract_text,
        (COALESCE((SELECT string_agg(d.name, '、' ORDER BY d.name) FROM (SELECT DISTINCT COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = x.actor_no LIMIT 1), x.actor_no, '') AS name FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'chat' AND x.design_id IS NULL AND x.actor_no IS DISTINCT FROM w.pm_no) d), '還沒有'))::text AS dev_name,
        (tk.talk_text)::text AS talk_text,
        (w.pm_no)::character varying(40) AS pm_no,
        (NULL)::integer AS case_id,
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
        (NULL)::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (vs.given)::integer AS version,
        (vs.given > 0)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (COALESCE(d.look_text, '還沒看過'))::text AS look_text,
        (COALESCE(d.agree_text, '還沒確認'))::text AS agree_text,
        (NULL)::character varying(40) AS actor_no,
        (r.created_at)::timestamp with time zone AS created_at
   FROM request.vw_request r
   LEFT JOIN customer.vw_customer p ON p.id = r.party_id
   LEFT JOIN customer.vw_customer c ON c.id = COALESCE(p.parent_id, p.id)
   LEFT JOIN LATERAL (SELECT o.name FROM customer.vw_customer o WHERE o.type = 'person' AND o.parent_id = c.id ORDER BY o.is_primary DESC, o.id LIMIT 1) k ON true
   CROSS JOIN LATERAL (SELECT COALESCE(r.owner_no, (SELECT x.actor_no FROM pm.pm x WHERE x.request_id = r.id AND x.type IN ('sample', 'quote', 'chat') AND x.actor_no IS NOT NULL ORDER BY x.id LIMIT 1)) AS pm_no) w
   -- 最近一次退回上一階段：它之前的給樣品、放樣品、報價、客戶確認不再算階段，階段從它寫的那一格往下走
   LEFT JOIN LATERAL (SELECT x.id, x.body, x.created_at FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'back' ORDER BY x.id DESC LIMIT 1) bk ON true
   CROSS JOIN LATERAL (
        SELECT max(x.created_at) FILTER (WHERE x.type = 'sample') AS sample_at,
               max(x.created_at) FILTER (WHERE x.type = 'sample_put') AS put_at,
               max(x.id) FILTER (WHERE x.type = 'sample') AS sample_id,
               max(x.id) FILTER (WHERE x.type = 'sample_put') AS put_id,
               max(x.id) FILTER (WHERE x.type = 'quote') AS quote_id,
               max(x.id) FILTER (WHERE x.type = 'quote' AND x.id > COALESCE(bk.id, 0)) AS quote_live,
               max(x.id) FILTER (WHERE x.type = 'sample_put' AND x.id > COALESCE(bk.id, 0)) AS put_live,
               max(x.id) FILTER (WHERE x.type = 'sample' AND x.id > COALESCE(bk.id, 0)) AS sample_live,
               max(x.id) FILTER (WHERE x.type = 'cancel') AS cancel_id,
               max(x.id) FILTER (WHERE x.type = 'resume') AS resume_id,
               max(x.id) FILTER (WHERE x.type IN ('back', 'cancel', 'resume')) AS turn_id,
               max(x.created_at) FILTER (WHERE x.type IN ('back', 'cancel', 'resume')) AS turn_at,
               max(x.created_at) FILTER (WHERE x.type <> 'seen') AS last_at
          FROM pm.pm x WHERE x.request_id = r.id
       ) ev
   -- 給客戶到第幾版：一次放上來的是同一版
   CROSS JOIN LATERAL (SELECT (count(DISTINCT COALESCE(x.parent_id, x.id)))::integer AS given FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'sample_put' AND x.id < ev.sample_id) vs
   LEFT JOIN LATERAL (SELECT b.look_text, b.agree_text, b.version FROM design.vw_design b WHERE b.type = 'book' AND b.case_id = r.id) d ON true
   -- 報價單編號：Q-年份-那一年的第幾張
   LEFT JOIN LATERAL (
        SELECT x.created_at,
               'Q-' || to_char(x.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY') || '-' || lpad((SELECT count(*) FROM pm.pm y WHERE y.type = 'quote' AND y.id <= x.id
                    AND to_char(y.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY') = to_char(x.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY'))::text, 4, '0') AS quote_no
          FROM pm.pm x WHERE x.id = ev.quote_live
       ) q ON true
   -- 現在的需求：對話裡最新的 PLAN.md
   LEFT JOIN LATERAL (SELECT x.id FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'file' AND lower(x.name) = 'plan.md' ORDER BY x.id DESC LIMIT 1) pl ON true
   -- 取消這張單蓋過其他階段，退回（resume）之後回到取消前的階段
   CROSS JOIN LATERAL (SELECT CASE WHEN COALESCE(ev.cancel_id, 0) > COALESCE(ev.resume_id, 0) THEN 'cancelled' WHEN r.type = 'O' THEN 'order' WHEN ev.quote_live IS NOT NULL THEN 'quoted' WHEN ev.put_live > COALESCE(ev.sample_id, 0) THEN 'ready'
        WHEN d.version = vs.given AND (bk.id IS NULL OR EXISTS (SELECT 1 FROM design.vw_design a WHERE a.type = 'agree' AND a.case_id = r.id AND a.created_at > bk.created_at)) THEN 'agreed'
        WHEN ev.sample_live IS NOT NULL THEN 'sample' ELSE COALESCE(bk.body, 'confirm') END AS stage) st
   -- 新訊息：對話裡排在登入的人看過的那一則後面的有幾則
   CROSS JOIN LATERAL (
        SELECT (count(*))::integer AS fresh
          FROM pm.pm x WHERE x.request_id = r.id AND x.type = 'chat'
           AND x.id > COALESCE((SELECT max(s.parent_id) FROM pm.pm s WHERE s.request_id = r.id AND s.type = 'seen' AND s.account_id = NULLIF(current_setting('app.account_id', true), '')::int), 0)
           AND NOT EXISTS (SELECT 1 FROM design.vw_design g WHERE g.type IN ('note', 'reply') AND g.case_id = x.request_id AND g.id = (x.design_id)::text AND g.gone)
       ) nw
   -- 跟客戶的往來：單上的往來紀錄，加上給樣品、客戶確認、給報價
   CROSS JOIN LATERAL (
        SELECT COALESCE(string_agg(to_char(t.at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') || ' ' || t.who || '（' || t.channel || '）：' || t.said, E'\n' ORDER BY t.at DESC), '還沒有') AS talk_text
          FROM (
                SELECT (e.m ->> 'created_at')::timestamp with time zone AS at,
                       CASE WHEN e.m ->> 'direction' = 'in' THEN COALESCE(CASE WHEN p.type = 'person' THEN p.name END, k.name, c.name, '客戶')
                            ELSE COALESCE(NULLIF(COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = (e.m ->> 'author_no') LIMIT 1), (e.m ->> 'author_no'), ''), ''), '系統') END AS who,
                       CASE e.m ->> 'channel' WHEN 'email' THEN 'Email' WHEN 'web' THEN '官網' ELSE '後台' END AS channel,
                       COALESCE(NULLIF(e.m ->> 'body', ''), '（' || COALESCE(e.m ->> 'file_name', e.m ->> 'message_type', '') || '）') AS said
                  FROM jsonb_array_elements(r.messages) e(m)
                UNION ALL
                SELECT x.created_at, COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = x.actor_no LIMIT 1), x.actor_no, ''), '後台',
                       CASE x.type WHEN 'sample' THEN '樣品第 ' || (SELECT count(DISTINCT COALESCE(y.parent_id, y.id)) FROM pm.pm y WHERE y.request_id = r.id AND y.type = 'sample_put' AND y.id < x.id) || ' 版給了客戶' ELSE '報價給了客戶，編號 ' || COALESCE(q.quote_no, '') END
                  FROM pm.pm x WHERE x.request_id = r.id AND (x.type = 'sample' OR x.id = ev.quote_id)
                UNION ALL
                SELECT a.created_at, a.who, CASE WHEN a.us THEN '後台' ELSE '樣品' END, a.body FROM design.vw_design a WHERE a.type = 'agree' AND a.case_id = r.id
               ) t
       ) tk
  WHERE r.type IN ('T', 'O')
UNION ALL
-- 跟開發的對話的一則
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = m.actor_no LIMIT 1), m.actor_no, m.name, ''))::character varying(100) AS who,
        (left(COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = m.actor_no LIMIT 1), m.actor_no, m.name, ''), 1))::character varying(1) AS letter,
        (to_char(m.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(m.body, '') || COALESCE(d.body, ''))::text AS body,
        (m.design_id IS NULL AND m.actor_no IS DISTINCT FROM (SELECT COALESCE(r.owner_no, (SELECT x.actor_no FROM pm.pm x WHERE x.request_id = r.id AND x.type IN ('sample', 'quote', 'chat') AND x.actor_no IS NOT NULL ORDER BY x.id LIMIT 1)) FROM request.vw_request r WHERE r.id = m.request_id))::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (COALESCE((SELECT jsonb_agg(jsonb_build_object('id', f.id::text, 'name', f.name, 'size', CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END) ORDER BY f.id) FROM pm.pm f WHERE f.type = 'file' AND f.parent_id = m.id AND NOT lower(f.name) ~ '\.(png|jpe?g|gif|webp)$'), '[]'::jsonb) || COALESCE(d.files::jsonb, '[]'::jsonb))::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (COALESCE((SELECT jsonb_agg(jsonb_build_object('id', f.id::text, 'name', f.name, 'size', CASE WHEN f.size >= 1048576 THEN round(f.size / 1048576.0, 1)::text || ' MB' WHEN f.size >= 1024 THEN round(f.size / 1024.0)::text || ' KB' ELSE f.size::text || ' B' END) ORDER BY f.id) FROM pm.pm f WHERE f.type = 'file' AND f.parent_id = m.id AND lower(f.name) ~ '\.(png|jpe?g|gif|webp)$'), '[]'::jsonb) || COALESCE(d.pictures::jsonb, '[]'::jsonb))::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (m.actor_no)::character varying(40) AS actor_no,
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
   -- 客戶在樣品寫的：字照他現在寫的，檔也列，刪掉的不列
   LEFT JOIN LATERAL (SELECT v.body, v.gone, v.files, v.pictures FROM design.vw_design v WHERE m.design_id IS NOT NULL AND v.type IN ('note', 'reply') AND v.case_id = m.request_id AND v.id = (m.design_id)::text) d ON true
  WHERE m.type = 'chat' AND d.gone IS NOT TRUE
UNION ALL
-- 開發的人放上來的一個樣品：檔案或網址
 SELECT ('sample_put')::character varying(20) AS type,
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (m.parent_id)::bigint AS parent_id,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = m.actor_no LIMIT 1), m.actor_no, ''))::character varying(100) AS who,
        (left(COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = m.actor_no LIMIT 1), m.actor_no, ''), 1))::character varying(1) AS letter,
        (to_char(m.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(m.body, ''))::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (m.size)::integer AS size,
        (m.content)::bytea AS content,
        (m.content_type)::character varying(100) AS content_type,
        (CASE WHEN m.size IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(jsonb_build_object('id', m.id::text, 'name', m.name, 'size', CASE WHEN m.size >= 1048576 THEN round(m.size / 1048576.0, 1)::text || ' MB' WHEN m.size >= 1024 THEN round(m.size / 1024.0)::text || ' KB' ELSE m.size::text || ' B' END)) END)::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (m.actor_no)::character varying(40) AS actor_no,
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
  WHERE m.type = 'sample_put'
UNION ALL
-- 一版樣品：一次放上來的檔案和網址是同一版，第幾版照放上來的順序
 SELECT ('version')::character varying(20) AS type,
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (v.request_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = v.actor_no LIMIT 1), v.actor_no, ''))::character varying(100) AS who,
        (left(COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = v.actor_no LIMIT 1), v.actor_no, ''), 1))::character varying(1) AS letter,
        (to_char(v.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (NULL)::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (COALESCE(v.files, '[]'::jsonb))::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (v.no)::integer AS version,
        (v.last_id < COALESCE((SELECT max(s.id) FROM pm.pm s WHERE s.request_id = v.request_id AND s.type = 'sample'), 0))::boolean AS given,
        (COALESCE(v.links, '[]'::jsonb))::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (v.actor_no)::character varying(40) AS actor_no,
        (v.created_at)::timestamp with time zone AS created_at
   FROM (
        SELECT COALESCE(m.parent_id, m.id) AS id, m.request_id, min(m.actor_no) AS actor_no, min(m.created_at) AS created_at, max(m.id) AS last_id,
               string_agg(m.name, '、' ORDER BY m.id) AS name,
               jsonb_agg(jsonb_build_object('id', m.id::text, 'name', m.name, 'size', CASE WHEN m.size >= 1048576 THEN round(m.size / 1048576.0, 1)::text || ' MB' WHEN m.size >= 1024 THEN round(m.size / 1024.0)::text || ' KB' ELSE m.size::text || ' B' END) ORDER BY m.id) FILTER (WHERE m.size IS NOT NULL) AS files,
               jsonb_agg(m.body ORDER BY m.id) FILTER (WHERE m.size IS NULL) AS links,
               row_number() OVER (PARTITION BY m.request_id ORDER BY COALESCE(m.parent_id, m.id)) AS no
          FROM pm.pm m
         WHERE m.type = 'sample_put'
         GROUP BY COALESCE(m.parent_id, m.id), m.request_id
       ) v
UNION ALL
-- 對話裡的一個檔
 SELECT ('file')::character varying(20) AS type,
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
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
        (NULL)::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(40) AS actor_no,
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
  WHERE m.type = 'file'
UNION ALL
-- 需求的一行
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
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
        (NULL)::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        ((SELECT (x.vector)::text FROM embedding.vw_embedding x WHERE x.source_db = 'service' AND x.source_table = 'pm' AND x.source_id = m.id LIMIT 1))::text AS vector,
        ((SELECT x.model FROM embedding.vw_embedding x WHERE x.source_db = 'service' AND x.source_table = 'pm' AND x.source_id = m.id LIMIT 1))::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(40) AS actor_no,
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
  WHERE m.type = 'need'
UNION ALL
-- 問過的一次需求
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
        (NULL)::text AS dev_name,
        (NULL)::text AS talk_text,
        (NULL)::character varying(40) AS pm_no,
        (m.request_id)::integer AS case_id,
        (NULL)::bigint AS parent_id,
        (COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = m.actor_no LIMIT 1), m.actor_no, ''))::character varying(100) AS who,
        (left(COALESCE((SELECT u.name FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = m.actor_no LIMIT 1), m.actor_no, ''), 1))::character varying(1) AS letter,
        (to_char(m.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))::character varying(16) AS at_text,
        (COALESCE(m.body, ''))::text AS body,
        (NULL)::boolean AS dev,
        (NULL)::integer AS fresh,
        (NULL)::integer AS size,
        (NULL)::bytea AS content,
        (NULL)::character varying(100) AS content_type,
        (NULL)::text AS files,
        (COALESCE(m.found, '[]'::jsonb))::text AS found,
        (CASE WHEN m.found IS NULL THEN '需求還在準備，這一次沒找；等一下再問一次' WHEN jsonb_array_length(m.found) = 0 THEN '找不到相關的，換一個說法再問' WHEN m.found -> 0 ->> 'sure' = 'false' THEN '不確定，最接近的 ' || jsonb_array_length(m.found) || ' 段' ELSE '相關的 ' || jsonb_array_length(m.found) || ' 段' END)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (m.actor_no)::character varying(40) AS actor_no,
        (m.created_at)::timestamp with time zone AS created_at
   FROM pm.pm m
  WHERE m.type = 'ask'
UNION ALL
-- 功能選單的「案件」右邊的數字：有新訊息的案件有幾個；永遠一列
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
        (NULL)::character varying(20) AS quote_no,
        (NULL)::text AS apply_text,
        (NULL)::text AS contract_text,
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
        (NULL)::text AS files,
        (NULL)::text AS found,
        (NULL)::text AS found_say,
        (NULL)::text AS vector,
        (NULL)::character varying(100) AS vector_model,
        (NULL)::integer AS version,
        (NULL)::boolean AS given,
        (NULL)::text AS links,
        (NULL)::text AS pictures,
        (NULL)::text AS look_text,
        (NULL)::text AS agree_text,
        (NULL)::character varying(40) AS actor_no,
        (now())::timestamp with time zone AS created_at
   FROM (
        SELECT x.request_id
          FROM pm.pm x
         WHERE x.type = 'chat'
           AND NOT EXISTS (SELECT 1 FROM design.vw_design g WHERE g.type IN ('note', 'reply') AND g.case_id = x.request_id AND g.id = (x.design_id)::text AND g.gone)
         GROUP BY x.request_id
        HAVING max(x.id) > COALESCE((SELECT max(s.parent_id) FROM pm.pm s WHERE s.request_id = x.request_id AND s.type = 'seen' AND s.account_id = NULLIF(current_setting('app.account_id', true), '')::int), 0)
       ) f;

COMMENT ON VIEW pm.vw_pm IS 'PM 的頁要讀的每一列：客戶（customer、removed）、案件（case）、跟開發的對話（chat、file）、需求（need、ask），以 type 區分。';

COMMENT ON COLUMN pm.vw_pm.type IS 'customer＝客戶清單的一列；removed＝刪掉的客戶；case＝案件清單的一列；chat＝跟開發的對話的一則；sample_put＝放上來的一個樣品；version＝一版樣品；file＝對話裡的一個檔；need＝需求的一行；ask＝問過的一次需求；fresh＝登入的人有新訊息的案件有幾個，永遠一列。';

COMMENT ON COLUMN pm.vw_pm.id IS '[customer][removed] 那一家客戶的編號。[case] 那一張單的編號。[chat][sample_put][file][need][ask] pm 那一列的編號。[version] 那一版的編號：放的時候在對話裡寫的那一則。';

COMMENT ON COLUMN pm.vw_pm.name IS '[customer][removed] 客戶的名稱。[file] 檔名。[need] 這一行在哪一段：那一段的名稱。';

COMMENT ON COLUMN pm.vw_pm.source IS '[customer][case] 客戶從哪裡來。';

COMMENT ON COLUMN pm.vw_pm.want IS '[customer] 想做的項目。';

COMMENT ON COLUMN pm.vw_pm.budget IS '[customer] 預算。';

COMMENT ON COLUMN pm.vw_pm.contact IS '[customer] 聯絡人：主要聯絡人，沒指定是最早建的那一位。[case] 提這張單的那個人，單掛在客戶上時是客戶的聯絡人。';

COMMENT ON COLUMN pm.vw_pm.phone IS '[customer] 聯絡人的電話。';

COMMENT ON COLUMN pm.vw_pm.email IS '[customer] 聯絡人的信箱。';

COMMENT ON COLUMN pm.vw_pm.platform_no IS '[customer] 平台上的案件編號。';

COMMENT ON COLUMN pm.vw_pm.note IS '[customer] 備註。';

COMMENT ON COLUMN pm.vw_pm.kind IS '[customer][removed] 客戶的種類，照這個客戶和底下聯絡人的訂單（O）有幾張算：兩張以上是 PA（客戶），其他是 PPA（潛在客戶）。';


COMMENT ON COLUMN pm.vw_pm.open IS '[customer] 有沒有還沒結案的洽詢；有的話不能再開一張。';

COMMENT ON COLUMN pm.vw_pm.cases_text IS '[customer] 這家客戶的每一張單：單號和主旨，用頓號隔開；沒有時寫「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.found_text IS '[customer] 建立的時間，台北時間，2026-12-14 14:30 的格式。';

COMMENT ON COLUMN pm.vw_pm.row_text IS '[customer][removed] customer 裡客戶那一列的原值（JSON）；改客戶時整列帶回去。';

COMMENT ON COLUMN pm.vw_pm.contact_text IS '[customer] customer 裡聯絡人那一列的原值（JSON）；沒有聯絡人是空的。';

COMMENT ON COLUMN pm.vw_pm.party_id IS '[customer] 開洽詢時單掛在誰身上：聯絡人，沒有聯絡人是客戶自己。';

COMMENT ON COLUMN pm.vw_pm.removed_id IS '[removed] 刪除的那一列在 pm 的編號；把它刪掉就是復原。[case] 最近一次退回上一階段、取消這張單（back、cancel、resume）在 pm 的編號；把它刪掉就是復原。';

COMMENT ON COLUMN pm.vw_pm.undo IS '[removed] 還能不能復原：刪掉後 15 秒內。[case] removed_id 那一列寫下後 15 秒內。';

COMMENT ON COLUMN pm.vw_pm.no IS '[case] 單號。';

COMMENT ON COLUMN pm.vw_pm.customer IS '[case] 客戶的名稱。';

COMMENT ON COLUMN pm.vw_pm.customer_id IS '[case] 客戶的編號。';

COMMENT ON COLUMN pm.vw_pm.subject IS '[case] 主旨。';

COMMENT ON COLUMN pm.vw_pm.stage IS '[case] 走到哪一步：confirm＝確認中；ready＝樣品好了（開發的人放上來的最新一版，還沒給客戶）；sample＝已給樣品；agreed＝客戶確認了，之後沒有新的一版；quoted＝已報價；order＝訂單；cancelled＝已取消。最近一次退回上一階段之前的給樣品、放樣品、報價、客戶確認不算，沒有之後的就是退回時寫的那一格。';

COMMENT ON COLUMN pm.vw_pm.stage_text IS '[case] stage 在畫面上的字。';

COMMENT ON COLUMN pm.vw_pm.progress_text IS '[case] 開發進度：開發的人在對話裡最新回的那一則；還沒回是空字串。';

COMMENT ON COLUMN pm.vw_pm.plan IS '[case] 有沒有需求。';

COMMENT ON COLUMN pm.vw_pm.plan_id IS '[case] 現在的需求是哪一個檔：對話裡最新的 PLAN.md 那一列；沒有是空的。';

COMMENT ON COLUMN pm.vw_pm.last_text IS '[case] 最近一次有動靜的時間，台北時間。';

COMMENT ON COLUMN pm.vw_pm.sample_text IS '[case] 樣品走到哪裡：「還沒有」「<時間> 放上來，還沒給客戶」「第 N 版，<時間> 給了客戶」。';

COMMENT ON COLUMN pm.vw_pm.quote_text IS '[case] 報價給了沒：「<報價單編號>，<時間> 給的」或「還沒給」。';

COMMENT ON COLUMN pm.vw_pm.quote_no IS '[case] 報價單編號：Q-年份-那一年的第幾張；還沒給是空的。';

COMMENT ON COLUMN pm.vw_pm.apply_text IS '[case] 申請表單送出了沒。';

COMMENT ON COLUMN pm.vw_pm.contract_text IS '[case] 合約：還沒有產出合約的地方，固定是「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.dev_name IS '[case] 開發的人：在對話裡回過的人，用頓號隔開；沒有時寫「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.talk_text IS '[case] 跟客戶的往來，一則一行，新的在上面：時間、誰（管道）：內容；沒有時寫「還沒有」。';

COMMENT ON COLUMN pm.vw_pm.pm_no IS '[case] 這張單的 PM：負責的人；沒指定時是第一個在這張單給樣品、給報價或寫對話的人。';

COMMENT ON COLUMN pm.vw_pm.case_id IS '[chat][sample_put][version][file][need][ask] 哪一張單；[customer] 他最新的那一張單，一張都沒有是空的。';

COMMENT ON COLUMN pm.vw_pm.parent_id IS '[file] 在哪一則對話裡。[sample_put] 放的時候在對話裡寫的那一則。[need] 從哪一個檔拆出來的。';

COMMENT ON COLUMN pm.vw_pm.who IS '[chat][sample_put][version][ask] 誰：人員的姓名；客戶在樣品寫的是他填的名字。';

COMMENT ON COLUMN pm.vw_pm.letter IS '[chat][sample_put][version][ask] 頭像上的字：姓名的第一個字。';

COMMENT ON COLUMN pm.vw_pm.at_text IS '[chat][sample_put][version][ask] 時間，台北時間。';

COMMENT ON COLUMN pm.vw_pm.body IS '[chat] 說的話。[sample_put] 樣品的網址；放的是檔案時是空字串。[need] 這一行的原文。[ask] 問的那一句。';

COMMENT ON COLUMN pm.vw_pm.dev IS '[chat] 是不是開發的人說的：不是這張單的 PM 說的就是，客戶在樣品寫的不是。';

COMMENT ON COLUMN pm.vw_pm.fresh IS '[case] 對話裡有幾則登入的人還沒看過。[fresh] 有還沒看過的對話的案件有幾個。';

COMMENT ON COLUMN pm.vw_pm.size IS '[file][sample_put] 檔案的大小，位元組。[need] 第幾行。';

COMMENT ON COLUMN pm.vw_pm.content IS '[file][sample_put] 檔案的內容。';

COMMENT ON COLUMN pm.vw_pm.content_type IS '[file][sample_put] 檔案的種類。';

COMMENT ON COLUMN pm.vw_pm.files IS '[chat] 這一則附的檔（圖片在 pictures），[version] 這一版的每一個檔，[sample_put] 放上來的那一個檔（網址的是空陣列），JSON 陣列的文字：每一個是編號 id、檔名 name、大小寫成的字 size。';

COMMENT ON COLUMN pm.vw_pm.found IS '[ask] 找到的那幾段，JSON 陣列的文字：每一段是名稱 name、目的 purpose、相關的那幾條 lines（每一條是 text）、有沒有把握 sure（false 是只列最接近的；舊的沒有這一欄，算有把握）。';

COMMENT ON COLUMN pm.vw_pm.found_say IS '[ask] 找到幾段寫成的字：「相關的 N 段」；沒把握、只列最接近的是「不確定，最接近的 N 段」；「找不到相關的，換一個說法再問」；需求還沒轉成向量、沒找的是「需求還在準備，這一次沒找；等一下再問一次」。';

COMMENT ON COLUMN pm.vw_pm.vector IS '[need] 這一行的向量，寫成文字：[第 1 個數,第 2 個數,…]；還沒轉好是空的。';

COMMENT ON COLUMN pm.vw_pm.vector_model IS '[need] 這一行的向量是哪一個模型轉的；還沒轉好是空的。';

COMMENT ON COLUMN pm.vw_pm.version IS '[version] 第幾版，從 1 開始。[case] 給客戶到第幾版；還沒給過是 0。';

COMMENT ON COLUMN pm.vw_pm.given IS '[version] 給過客戶沒有。[case] 給過客戶沒有。';

COMMENT ON COLUMN pm.vw_pm.links IS '[version] 這一版的每一個網址，JSON 陣列的文字。';

COMMENT ON COLUMN pm.vw_pm.pictures IS '[chat] 這一則附的圖片（png、jpg、gif、webp），形狀跟 files 一樣。';

COMMENT ON COLUMN pm.vw_pm.look_text IS '[case] 客戶看樣品：看過幾次、最後什麼時候、留言幾則、幾則還沒改好；還沒看過寫「還沒看過」。';

COMMENT ON COLUMN pm.vw_pm.agree_text IS '[case] 客戶確認：誰、什麼時候、第幾版；沒有寫「還沒確認」。';

COMMENT ON COLUMN pm.vw_pm.actor_no IS '[removed][chat][sample_put][ask] 誰做的：人員的 AD。';

COMMENT ON COLUMN pm.vw_pm.created_at IS '那一列建立的時刻；removed 是刪除的時刻。';

GRANT SELECT ON pm.vw_pm TO kunigo;
