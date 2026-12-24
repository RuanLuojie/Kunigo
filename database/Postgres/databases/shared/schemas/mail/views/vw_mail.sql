-- 信：寄信、收信和 WebMail 要看的每一樣東西，以 type 分種類
CREATE VIEW mail.vw_mail WITH (security_invoker = true) AS
WITH letter AS NOT MATERIALIZED (
    SELECT m.*, 'mail'::text AS kind FROM mail.mail AS m WHERE m.type = 'mail' AND m.account_id IS NULL
    UNION ALL
    SELECT m.*, 'sent'::text AS kind FROM mail.mail AS m WHERE m.type = 'mail' AND m.account_id IS NOT NULL
), tried AS NOT MATERIALIZED (
    SELECT s.mail_id, s.attempt, s.created_at, s.expires_at, r.outcome,
           COALESCE(n.name, n.type, '已刪除的寄件服務') AS sender_name,
           COALESCE(NULLIF(concat_ws(' ', (r.status_code)::text, COALESCE(r.response ->> 'error', r.response ->> 'message', r.response #>> '{}')), ''), '沒有寫原因') AS reason
      FROM mail.mail AS s
      LEFT JOIN mail.mail AS r ON r.mail_id = s.mail_id AND r.type = 'result' AND r.attempt = s.attempt
      LEFT JOIN sender.vw_sender AS n ON n.id = s.sender_id
     WHERE s.type = 'start'
), every AS NOT MATERIALIZED (
SELECT l.id,
       k.state,
       CASE WHEN ok.mail_id IS NULL THEN mail.next_sender(l.id) END AS sender_id,
       COALESCE((SELECT max(s.attempt) FROM mail.mail AS s WHERE s.mail_id = l.id AND s.type = 'start'), 0) + 1 AS attempt,
       COALESCE(l.sender, b.sender)::text AS "from",
       l.recipients,
       l.cc,
       l.bcc,
       l.reply_to,
       CASE WHEN l.account_id IS NULL THEN message_template.render(l.subject, x.variables, false) ELSE l.subject::text END AS subject,
       v.html,
       CASE WHEN l.account_id IS NULL
            THEN (SELECT jsonb_agg(jsonb_build_object('cid', i.code, 'content_type', i.content_type, 'content', encode(i.content, 'base64')))
                    FROM message_template.vw_message_template AS i
                   WHERE i.type = 'image' AND v.html LIKE '%cid:' || i.code || '%')
            ELSE (mail.inline(l.html)).images
       END AS images,
       v.variables,
       (SELECT NULLIF(COALESCE(l.attachments, '[]'::jsonb)
                      || COALESCE(jsonb_agg(jsonb_build_object('filename', f.subject, 'content', f.attachments -> 0 ->> 'content', 'content_type', f.attachments -> 0 ->> 'content_type')
                                            ORDER BY f.created_at, f.id), '[]'::jsonb), '[]'::jsonb)
          FROM mail.mail AS f WHERE f.type = 'file' AND f.mail_id = l.mail_id) AS attachments,
       l.headers,
       l.template_id,
       (SELECT jsonb_agg(jsonb_build_object('attempt', r.attempt, 'sender_id', r.sender_id, 'outcome', r.outcome,
                                            'status_code', r.status_code, 'response', r.response, 'at', r.created_at)
                         ORDER BY r.attempt)
          FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result') AS results,
       l.created_at,
       array_to_string(l.recipients, '、') AS recipient_text,
       CASE k.state
           WHEN 'sent' THEN '已寄出'
           WHEN 'sending' THEN '寄出中'
           WHEN 'uncertain' THEN '不確定'
           WHEN 'rejected' THEN '被拒：' || left(COALESCE((SELECT t.reason FROM tried AS t WHERE t.mail_id = l.id AND t.outcome = 'rejected' ORDER BY t.attempt DESC LIMIT 1), '沒有寫原因'), 80)
           ELSE '排著'
       END AS state_text,
       to_char(l.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') AS created_text,
       COALESCE((SELECT string_agg(format('第 %s 次　%s　%s：%s', t.attempt, to_char(t.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), t.sender_name,
                                          CASE WHEN t.outcome = 'sent' THEN '已寄出'
                                               WHEN t.outcome = 'rejected' THEN '被拒（' || t.reason || '）'
                                               WHEN t.expires_at > now() THEN '寄出中'
                                               ELSE '沒有結果' END), E'\n' ORDER BY t.attempt)
                   FROM tried AS t
                  WHERE t.mail_id = l.id), '還沒寄過') AS steps_text,
       l.kind AS type,
       l.text,
       l.mail_id AS draft_id,
       NULL::uuid AS source_id,
       CASE WHEN l.account_id IS NULL
            THEN COALESCE(regexp_replace(message_template.embed(message_template.render(l.html, y.variables, true)),
                                         '\shref\s*=\s*("[^"]*"|''[^'']*'')', '', 'gi'),
                          '<p style="margin:16px;font:14px/1.6 sans-serif;color:#6b6b68">這封信沒有留下內容</p>')
       END AS screen_html
  FROM letter AS l
  LEFT JOIN mail.mail AS ok ON ok.mail_id = l.id AND ok.type = 'result' AND ok.outcome = 'sent'
 CROSS JOIN LATERAL (
        SELECT CASE WHEN ok.mail_id IS NOT NULL THEN 'sent'
                    ELSE (SELECT CASE
                                     WHEN t.open_until > now() THEN 'sending'
                                     WHEN t.open_until IS NOT NULL THEN 'uncertain'
                                     WHEN t.refused AND mail.next_sender(l.id) IS NULL THEN 'rejected'
                                     ELSE 'queued'
                                 END
                            FROM (SELECT COALESCE((SELECT max(a.created_at) FROM mail.mail AS a WHERE a.mail_id = l.id AND a.type = 'retry'), '-infinity') AS at) AS o
                           CROSS JOIN LATERAL (
                                  SELECT (SELECT max(s.expires_at) FROM mail.mail AS s
                                           WHERE s.mail_id = l.id AND s.type = 'start' AND s.created_at >= o.at
                                             AND NOT EXISTS (SELECT 1 FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result' AND r.attempt = s.attempt)) AS open_until,
                                         EXISTS (SELECT 1 FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result' AND r.outcome = 'rejected' AND r.created_at >= o.at) AS refused) AS t)
               END AS state) AS k
  LEFT JOIN LATERAL (
        SELECT jsonb_strip_nulls(jsonb_build_object('company', c.name, 'support', c.support_email, 'site', c.site)) AS variables, c.sender
          FROM brand.vw_brand AS c
         ORDER BY c.id
         LIMIT 1) AS b ON true
 CROSS JOIN LATERAL (
        SELECT COALESCE(b.variables, '{}'::jsonb) || COALESCE(l.template_variables, '{}'::jsonb)
               || COALESCE(public.pgp_sym_decrypt(l.secret, current_setting('app.mail_key'))::jsonb, '{}'::jsonb) AS variables) AS x
 CROSS JOIN LATERAL (
        SELECT x.variables,
               CASE WHEN l.account_id IS NULL
                    THEN message_template.render(l.html, x.variables, true)
                    ELSE (mail.inline(l.html)).html
               END AS html) AS v
 CROSS JOIN LATERAL (
        SELECT COALESCE(b.variables, '{}'::jsonb) || COALESCE(l.template_variables, '{}'::jsonb)
               || COALESCE((SELECT jsonb_object_agg(g.name, '••••••••')
                              FROM (SELECT DISTINCT (regexp_matches(l.html, '\{\{\{([A-Za-z0-9_]+)\}\}\}', 'g'))[1] AS name) AS g
                             WHERE l.secret IS NOT NULL AND NOT ((COALESCE(b.variables, '{}'::jsonb) || COALESCE(l.template_variables, '{}'::jsonb)) ? g.name)), '{}'::jsonb) AS variables) AS y
UNION ALL
SELECT m.id,
       k.state,
       NULL::integer,
       NULL::integer,
       m.sender::text,
       m.recipients,
       m.cc,
       m.bcc,
       m.reply_to,
       m.subject::text,
       NULL::text,
       NULL::jsonb,
       NULL::jsonb,
       m.attachments,
       m.headers,
       NULL::character varying(100),
       NULL::jsonb,
       m.created_at,
       array_to_string(m.recipients, '、'),
       CASE k.state WHEN 'read' THEN '已讀' ELSE '未讀' END,
       to_char(m.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
       NULL::text,
       'received',
       m.text,
       NULL::uuid,
       NULL::uuid,
       NULL::text
  FROM mail.mail AS m
 LEFT JOIN mail.last_reads() AS r ON r.mail_id = m.id
 CROSS JOIN LATERAL (SELECT COALESCE(r.type, 'unread') AS state) AS k
 WHERE m.type = 'received'
UNION ALL
SELECT d.id,
       'draft',
       NULL::integer,
       NULL::integer,
       d.sender::text,
       d.recipients,
       d.cc,
       d.bcc,
       d.reply_to,
       d.subject::text,
       NULL::text,
       NULL::jsonb,
       NULL::jsonb,
       NULL::jsonb,
       d.headers,
       NULL::character varying(100),
       NULL::jsonb,
       d.updated_at,
       array_to_string(d.recipients, '、'),
       '草稿',
       to_char(d.updated_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
       NULL::text,
       'draft',
       d.text,
       NULL::uuid,
       d.mail_id,
       d.html
  FROM mail.mail AS d
 WHERE d.type = 'draft'
   AND NOT EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = d.id)
), label AS (
    SELECT t.outcome::text AS code, t.subject::text AS name, (t.headers ->> 'position')::integer AS position
      FROM mail.mail AS t
     WHERE t.type = 'label'
), flagged AS NOT MATERIALIZED (
    SELECT DISTINCT ON (g.mail_id) g.mail_id, g.type
      FROM mail.mail AS g
     WHERE g.type IN ('flag', 'unflag')
     ORDER BY g.mail_id, g.created_at DESC, g.id DESC
), tagged AS NOT MATERIALIZED (
    SELECT g.mail_id, string_agg(c.code, ' ' ORDER BY c.position) AS codes
      FROM (SELECT DISTINCT ON (u.mail_id, u.outcome) u.mail_id, u.outcome, u.type
              FROM mail.mail AS u
             WHERE u.type IN ('tag', 'untag')
             ORDER BY u.mail_id, u.outcome, u.created_at DESC, u.id DESC) AS g
      JOIN label AS c ON c.code = g.outcome
     WHERE g.type = 'tag'
     GROUP BY g.mail_id
), packed AS NOT MATERIALIZED (
    SELECT f.mail_id, (count(*))::integer AS file_count, (COALESCE(sum(f.size), 0))::integer AS file_size
      FROM mail.mail AS f
     WHERE f.type = 'file'
     GROUP BY f.mail_id
), shown AS NOT MATERIALIZED (
SELECT e.*,
       CASE e.type WHEN 'received' THEN COALESCE(NULLIF(btrim(regexp_replace(e."from", '\s*<[^<>]*>\s*$', ''), ' "'), ''), e."from")
                   WHEN 'draft' THEN COALESCE(NULLIF(e.recipient_text, ''), '（沒有收件者）')
                   ELSE e.recipient_text
       END AS who_text,
       CASE WHEN t.day >= t.today THEN '今天'
            WHEN t.day = t.today - 1 THEN '昨天'
            WHEN t.day >= t.week THEN '本週'
            WHEN t.day >= t.week - 7 THEN '上週'
            ELSE '更早'
       END AS part_text,
       CASE WHEN t.day >= t.today THEN t.half || ' ' || to_char(t.at, 'HH12:MI')
            WHEN t.day >= LEAST(t.week, t.today - 1) THEN '(週' || t.weekday || ') ' || t.half || ' ' || to_char(t.at, 'HH12:MI')
            WHEN to_char(t.at, 'YYYY') = to_char(t.today, 'YYYY') THEN to_char(t.at, 'MM/DD') || ' (週' || t.weekday || ')'
            ELSE to_char(t.at, 'YYYY/MM/DD')
       END AS brief_text,
       CASE WHEN e.type = 'sent' AND e.state <> 'sent' THEN e.state_text ELSE '' END AS mark_text,
       concat_ws(' ', CASE e.type WHEN 'received' THEN e."from" ELSE e.recipient_text END, e.subject, e.text) AS find_text,
       CASE e.type WHEN 'received' THEN COALESCE(NULLIF(array_to_string(e.reply_to, ', '), ''), substring(e."from" FROM '<([^<>]+)>'), e."from")
                   WHEN 'draft' THEN array_to_string(e.recipients, ', ')
       END AS answer_text,
       CASE WHEN e.type = 'received'
            THEN CASE WHEN e.subject ~* '^re:' THEN e.subject ELSE 'RE: ' || e.subject END
       END AS again_text,
       CASE WHEN e.type IN ('received', 'sent')
            THEN concat_ws(E'\n',
                           '________________________________',
                           '寄件者: ' || e."from",
                           '寄件日期: ' || e.created_text,
                           '收件者: ' || e.recipient_text,
                           '副本: ' || NULLIF(array_to_string(e.cc, '、'), ''),
                           '主旨: ' || e.subject,
                           '',
                           e.text)
       END AS quote_text,
       CASE WHEN e.type = 'received'
            THEN concat_ws(', ', COALESCE(NULLIF(array_to_string(e.reply_to, ', '), ''), substring(e."from" FROM '<([^<>]+)>'), e."from"),
                           (SELECT string_agg(COALESCE(substring(r.one FROM '<([^<>]+)>'), r.one), ', ' ORDER BY r.position) FROM unnest(e.recipients) WITH ORDINALITY AS r(one, position)))
       END AS all_text,
       CASE WHEN e.type IN ('received', 'sent')
            THEN CASE WHEN e.subject ~* '^fw:' THEN e.subject ELSE 'FW: ' || e.subject END
       END AS forward_text,
       COALESCE(array_to_string(e.cc, '、'), '') AS cc_text,
       CASE WHEN e.type IN ('sent', 'draft') THEN COALESCE(array_to_string(e.bcc, '、'), '') ELSE '' END AS bcc_text,
       CASE e.type WHEN 'received' THEN (SELECT string_agg(COALESCE(substring(r.one FROM '<([^<>]+)>'), r.one), ', ' ORDER BY r.position) FROM unnest(e.cc) WITH ORDINALITY AS r(one, position))
                   WHEN 'draft' THEN array_to_string(e.cc, ', ')
       END AS answer_cc_text,
       CASE WHEN e.type = 'draft' THEN array_to_string(e.bcc, ', ') END AS answer_bcc_text,
       p.box,
       CASE WHEN p.box IS NOT NULL AND g.type = 'flag' THEN 'flag' ELSE '' END AS flag,
       CASE WHEN p.box IS NOT NULL THEN COALESCE(c.codes, '') ELSE '' END AS tag,
       COALESCE(e.draft_id, e.id) AS file_id,
       COALESCE(n.file_count, 0) AS file_count,
       COALESCE(n.file_size, 0) AS file_size,
       NULL::text AS size_text,
       NULL::text AS content,
       NULL::text AS content_type,
       NULL::integer AS position,
       NULL::text AS count_text,
       CASE WHEN p.box <> 'gone' THEN mail.box_name(p.box) END AS box_text,
       CASE WHEN p.box <> 'gone' THEN 'all' END AS scope,
       NULL::integer AS depth,
       NULL::text AS trail,
       NULL::integer AS child_count,
       NULL::text AS rule_text,
       NULL::text AS action_text,
       CASE WHEN e.type = 'received' THEN btrim(COALESCE(substring(e."from" FROM '<([^<>]+)>'), e."from")) END AS address_text,
       CASE WHEN e.type IN ('received', 'sent')
            THEN concat('<div style="clear: both"><hr><div>',
                        '<b>寄件者:</b> ', mail.text_html(e."from"), '<br>',
                        '<b>寄件日期:</b> ', mail.text_html(e.created_text), '<br>',
                        '<b>收件者:</b> ', mail.text_html(e.recipient_text), '<br>',
                        '<b>副本:</b> ' || mail.text_html(NULLIF(array_to_string(e.cc, '、'), '')) || '<br>',
                        '<b>主旨:</b> ', mail.text_html(e.subject),
                        '</div><div><br></div><div>')
       END AS quote_head,
       CASE WHEN n.file_count > 0 THEN 'attached' ELSE '' END AS attached
  FROM every AS e
 CROSS JOIN LATERAL (SELECT (e.created_at AT TIME ZONE (SELECT brand.time_zone())) AS at, (now() AT TIME ZONE (SELECT brand.time_zone()))::date AS today) AS t0
 CROSS JOIN LATERAL (
        SELECT t0.at, t0.today, (t0.at)::date AS day, (date_trunc('week', (t0.today)::timestamp))::date AS week,
               CASE WHEN EXTRACT(hour FROM t0.at) < 12 THEN '上午' ELSE '下午' END AS half,
               (ARRAY['日', '一', '二', '三', '四', '五', '六'])[(EXTRACT(dow FROM t0.at))::integer + 1] AS weekday) AS t
  LEFT JOIN mail.last_moves() AS v ON v.mail_id = e.id
  LEFT JOIN flagged AS g ON g.mail_id = e.id
  LEFT JOIN tagged AS c ON c.mail_id = e.id
  LEFT JOIN packed AS n ON n.mail_id = COALESCE(e.draft_id, e.id)
 CROSS JOIN LATERAL (SELECT CASE WHEN e.type <> 'mail' THEN mail.box_of(v.box, e.type) END AS box) AS p
), place AS (
    SELECT k.id, k.box::text AS code, k.subject::text AS name, (k.headers ->> 'position')::integer AS position, NULL::uuid AS parent, 0 AS depth, ''::text AS trail, 0 AS child_count, true AS fixed,
           k.headers ->> 'icon' AS icon, k.headers ->> 'blank' AS blank_text, k.headers ->> 'who' AS who_text, k.headers ->> 'count' AS counted,
           (k.headers ->> 'read_all')::boolean AS read_all, (k.headers ->> 'movable')::boolean AS movable
      FROM mail.mail AS k
     WHERE k.type = 'box'
    UNION ALL
    SELECT t.id, (t.id)::text, t.name, 1000 + (row_number() OVER (ORDER BY t.path, t.id))::integer, t.parent, t.depth, t.trail,
           (SELECT count(*) FROM mail.mail AS u WHERE u.type = 'folder' AND u.mail_id = t.id)::integer, false,
           'folder', '這個資料夾沒有信', '寄件者', 'unread', true, true
      FROM (
                WITH RECURSIVE tree AS (
                    SELECT g.id, g.subject::text AS name, NULL::uuid AS parent, ARRAY[g.subject::text] AS path, 0 AS depth, ''::text AS trail
                      FROM mail.mail AS g
                     WHERE g.type = 'folder'
                       AND NOT EXISTS (SELECT 1 FROM mail.mail AS u WHERE u.id = g.mail_id AND u.type = 'folder')
                    UNION ALL
                    SELECT g.id, g.subject::text, w.id, w.path || g.subject::text, w.depth + 1, ltrim(w.trail || ' ' || (w.id)::text)
                      FROM mail.mail AS g
                      JOIN tree AS w ON g.mail_id = w.id
                     WHERE g.type = 'folder' AND w.depth < 20)
                SELECT * FROM tree) AS t
), post AS NOT MATERIALIZED (
    SELECT m.id, m.type, m.state, m.subject, m.created_at, m."from", m.recipient_text, m.cc_text, m.bcc_text,
           m.state_text, m.created_text, m.text, m.screen_html,
           m.who_text, m.part_text, m.brief_text, m.mark_text, m.find_text,
           m.answer_text, m.answer_cc_text, m.answer_bcc_text, m.all_text, m.again_text, m.forward_text, m.source_id,
           m.box, m.box_text, m.flag, m.tag, m.attached, m.file_id, m.file_count, m.file_size, m.address_text,
           CASE WHEN m.type = 'draft' THEN (SELECT q.quote_head FROM shown AS q WHERE q.id = m.source_id AND q.type IN ('received', 'sent')) ELSE m.quote_head END AS quote_head,
           CASE WHEN m.type = 'draft' THEN m.source_id ELSE m.id END AS quote_id,
           c.codes AS tag_codes,
           ARRAY(SELECT t.name FROM unnest(c.codes) WITH ORDINALITY AS u(code, n) JOIN label AS t ON t.code = u.code ORDER BY u.n) AS tag_names,
           a.about_text,
           CASE WHEN m.state = 'unread' THEN '未讀，' ELSE '' END || a.about_text AS spoken_text,
           CASE WHEN m.type = 'received' AND COALESCE(m.address_text, '') <> '' THEN jsonb_build_object('sender', m.address_text) ELSE '{}'::jsonb END AS rule_terms
      FROM shown AS m
     CROSS JOIN LATERAL (SELECT string_to_array(m.tag, ' ') AS codes) AS c
     CROSS JOIN LATERAL (
            SELECT concat_ws('，',
       NULLIF(m.who_text, ''),
                             COALESCE(NULLIF(m.subject, ''), '沒有主旨'),
       NULLIF(btrim(replace(replace(m.brief_text, '(', ''), ')', '')), ''),
       NULLIF(m.mark_text, ''),
                             CASE WHEN m.file_count > 0 THEN '有附件' END,
                             CASE WHEN m.flag = 'flag' THEN '有旗標' END,
                             (SELECT string_agg(t.name, '，' ORDER BY t.position) FROM label AS t WHERE t.code = ANY (c.codes))) AS about_text) AS a
     WHERE m.type IN ('received', 'sent', 'draft')
       AND m.box <> 'gone'
)
-- 信的內文（screen_html、quote_html）和摘要放在最外面：查清單時只替要顯示的那幾封算
SELECT u.type, u.id, u.mail_id, u.kind, u.state, u.state_text, u.subject, u."from", u.recipients, u.cc, u.bcc, u.reply_to, u.recipient_text, u.cc_text, u.bcc_text,
       u.who_text, u.address_text, u.created_at, u.created_text, u.part_text, u.brief_text,
       CASE WHEN u.type IN ('received', 'sent', 'draft') THEN (SELECT left(btrim(regexp_replace(COALESCE(m.text, ''), '\s+', ' ', 'g')), 120) FROM mail.mail AS m WHERE m.id = u.id) END AS preview_text,
       u.mark_text, u.find_text, u.about_text, u.spoken_text,
       u.steps_text, u.text, u.html,
       CASE WHEN u.type IN ('received', 'sent') THEN (SELECT mail.screen(m.html) FROM mail.mail AS m WHERE m.id = u.id) ELSE u.screen_html END AS screen_html,
       CASE WHEN u.type IN ('received', 'sent', 'draft') THEN u.quote_html || mail.quoted(CASE WHEN u.type = 'draft' THEN u.source_id ELSE u.id END) ELSE u.quote_html END AS quote_html,
       u.images, u.attachments, u.headers, u.sender_id, u.attempt, u.source_id, u.draft_id, u.answer_text, u.answer_cc_text, u.answer_bcc_text, u.all_text,
       u.again_text, u.forward_text, u.box, u.box_text, u.flag, u.tag, u.tag_codes, u.tag_names, u.attached, u.file_id, u.file_count,
       u.file_size, u.size_text, u.content, u.content_type, u.editable, u."position", u.count_text, u.depth, u.trail, u.child_count, u.is_fixed, u.icon,
       u.blank_text, u.read_all, u.movable, u.rule_text, u.action_text, u.rule_terms, u.when_sender, u.when_recipient, u.when_subject, u.when_body, u.when_without,
       u.when_attachment, u.then_move, u.then_read, u.then_flag, u.then_tag, u.then_delete, u.key, u.amount, u.part, u.level, u.what, u.result, u.go_code,
       u.trend_name, u.trend_unit, u.trend_who, u.facts, u.recent,
       CASE WHEN u.type = 'mail' THEN (SELECT jsonb_object_agg(p.employee_no, p.name) FROM principal.vw_principal AS p WHERE (p.type)::text = 'user') ->> event_log.changed_no('mail', (u.id)::text) END AS changed_by,
       CASE WHEN u.type = 'mail' THEN event_log.changed_text('mail', (u.id)::text) END AS changed_text
  FROM (
-- Kunigo 排進來的信
SELECT ('mail')::text AS type,
       (s.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind,
       (s.state)::text AS state,
       (s.state_text)::text AS state_text,
       (s.subject)::text AS subject,
       NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to,
       (s.recipient_text)::text AS recipient_text,
       NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text,
       (s.created_at)::timestamp with time zone AS created_at,
       (s.created_text)::text AS created_text,
       NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text, NULL::text AS about_text,
       NULL::text AS spoken_text,
       (s.steps_text)::text AS steps_text,
       NULL::text AS text, NULL::text AS html,
       (s.screen_html)::text AS screen_html,
       NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt,
       NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text,
       NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag, NULL::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       -(extract(epoch FROM s.created_at) * 1000000)::bigint AS "position", NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed,
       NULL::text AS icon, NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text,
       NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without,
       NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete,
       NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result,
       NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM shown AS s
 WHERE s.type = 'mail'
UNION ALL
-- WebMail 的信：收到的、寄出的、草稿
SELECT (m.type)::text AS type,
       (m.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind,
       (m.state)::text AS state,
       (m.state_text)::text AS state_text,
       (m.subject)::text AS subject,
       (m."from")::text AS "from",
       NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to,
       (m.recipient_text)::text AS recipient_text,
       (m.cc_text)::text AS cc_text,
       (m.bcc_text)::text AS bcc_text,
       (m.who_text)::text AS who_text,
       (m.address_text)::text AS address_text,
       (m.created_at)::timestamp with time zone AS created_at,
       (m.created_text)::text AS created_text,
       (m.part_text)::text AS part_text,
       (m.brief_text)::text AS brief_text,
       NULL::text AS preview_text,
       (m.mark_text)::text AS mark_text,
       (m.find_text)::text AS find_text,
       (m.about_text)::text AS about_text,
       (m.spoken_text)::text AS spoken_text,
       NULL::text AS steps_text,
       (m.text)::text AS text,
       NULL::text AS html,
       (m.screen_html)::text AS screen_html,
       (m.quote_head)::text AS quote_html,
       NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt,
       (m.source_id)::uuid AS source_id,
       NULL::uuid AS draft_id,
       (m.answer_text)::text AS answer_text,
       (m.answer_cc_text)::text AS answer_cc_text,
       (m.answer_bcc_text)::text AS answer_bcc_text,
       (m.all_text)::text AS all_text,
       (m.again_text)::text AS again_text,
       (m.forward_text)::text AS forward_text,
       (m.box)::text AS box,
       (m.box_text)::text AS box_text,
       (m.flag)::text AS flag,
       (m.tag)::text AS tag,
       (m.tag_codes)::text[] AS tag_codes,
       (m.tag_names)::text[] AS tag_names,
       (m.attached)::text AS attached,
       (m.file_id)::uuid AS file_id,
       (m.file_count)::integer AS file_count,
       (m.file_size)::integer AS file_size,
       NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable, NULL::bigint AS "position", NULL::text AS count_text,
       NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon, NULL::text AS blank_text,
       NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text,
       (m.rule_terms)::jsonb AS rule_terms,
       NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment,
       NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key,
       NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result, NULL::text AS go_code,
       NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM post AS m
UNION ALL
-- 附件
SELECT ('file')::text AS type,
       (f.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text,
       (f.subject)::text AS subject,
       NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text,
       NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text,
       (f.created_at)::timestamp with time zone AS created_at,
       NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text,
       NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text, NULL::text AS html, NULL::text AS screen_html,
       NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt,
       NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text,
       NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag, NULL::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached,
       (f.mail_id)::uuid AS file_id,
       NULL::integer AS file_count,
       (f.size)::integer AS file_size,
       (CASE WHEN f.size < 1048576 THEN (GREATEST(1, round(f.size / 1024.0)))::text || ' KB' ELSE (round(f.size / 1048576.0, 1))::text || ' MB' END)::text AS size_text,
       (f.attachments -> 0 ->> 'content')::text AS content,
       (COALESCE(NULLIF(f.attachments -> 0 ->> 'content_type', ''), 'application/octet-stream'))::text AS content_type,
       (EXISTS (SELECT 1 FROM mail.mail AS d WHERE d.id = f.mail_id AND d.type = 'draft' AND NOT EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = d.id)))::boolean AS editable,
       (SELECT count(*) FROM mail.mail AS g WHERE g.type = 'file' AND g.mail_id = f.mail_id AND (g.created_at < f.created_at OR (g.created_at = f.created_at AND g.id <= f.id)))::bigint AS "position",
       NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon,
       NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms,
       NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment,
       NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key,
       NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result, NULL::text AS go_code,
       NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM mail.mail AS f
 WHERE f.type = 'file'
UNION ALL
-- 信件匣
SELECT ('box')::text AS type,
       (b.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text,
       (b.name)::text AS subject,
       NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text,
       NULL::text AS cc_text, NULL::text AS bcc_text,
       (b.who_text)::text AS who_text,
       NULL::text AS address_text, NULL::timestamp with time zone AS created_at, NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text,
       NULL::text AS mark_text, NULL::text AS find_text, NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text,
       NULL::text AS html, NULL::text AS screen_html, NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers,
       NULL::integer AS sender_id, NULL::integer AS attempt,
       (b.parent)::uuid AS source_id,
       NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text, NULL::text AS again_text,
       NULL::text AS forward_text,
       (b.code)::text AS box,
       NULL::text AS box_text, NULL::text AS flag, NULL::text AS tag, NULL::text[] AS tag_codes, NULL::text[] AS tag_names,
       NULL::text AS attached, NULL::uuid AS file_id, NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text,
       NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       (b."position")::bigint AS "position",
       (CASE b.counted WHEN 'total' THEN CASE WHEN c.total > 0 THEN '[' || c.total || ']' ELSE '' END
             WHEN 'unread' THEN CASE WHEN c.unread > 0 THEN (c.unread)::text ELSE '' END
             ELSE ''
        END)::text AS count_text,
       (b.depth)::integer AS depth,
       (b.trail)::text AS trail,
       (b.child_count)::integer AS child_count,
       (b.fixed)::boolean AS is_fixed,
       (b.icon)::text AS icon,
       (b.blank_text)::text AS blank_text,
       (b.read_all)::boolean AS read_all,
       (b.movable)::boolean AS movable,
       NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject,
       NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag,
       NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level,
       NULL::text AS what, NULL::text AS result, NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who,
       NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM place AS b
  LEFT JOIN (
        SELECT o.box, count(*) AS total, count(*) FILTER (WHERE o.type = 'received' AND o.state = 'unread') AS unread
          FROM shown AS o
         WHERE o.type IN ('received', 'sent', 'draft')
         GROUP BY o.box) AS c ON c.box = b.code
UNION ALL
-- 收信規則
SELECT ('rule')::text AS type,
       (r.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text, NULL::text AS subject, NULL::text AS "from",
       NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text, NULL::text AS cc_text,
       NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text,
       (r.created_at)::timestamp with time zone AS created_at,
       NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text,
       NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text, NULL::text AS html, NULL::text AS screen_html,
       NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt,
       NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text,
       NULL::text AS again_text, NULL::text AS forward_text,
       (r.headers #>> '{then,move}')::text AS box,
       NULL::text AS box_text, NULL::text AS flag,
       (r.headers #>> '{then,tag}')::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       (SELECT count(*) FROM mail.mail AS g WHERE g.type = 'rule' AND (g.created_at < r.created_at OR (g.created_at = r.created_at AND g.id <= r.id)))::bigint AS "position",
       NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon,
       NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable,
       (concat_ws('、',
                 '寄件者包含「' || NULLIF(btrim(r.headers #>> '{when,sender}'), '') || '」',
                 '收件者或副本包含「' || NULLIF(btrim(r.headers #>> '{when,recipient}'), '') || '」',
                 '主旨包含「' || NULLIF(btrim(r.headers #>> '{when,subject}'), '') || '」',
                 '內文包含「' || NULLIF(btrim(r.headers #>> '{when,body}'), '') || '」',
                 '不包含「' || NULLIF(btrim(r.headers #>> '{when,without}'), '') || '」',
                 CASE WHEN r.headers #> '{when,attachment}' = 'true'::jsonb THEN '有附件' END))::text AS rule_text,
       (concat_ws('、',
                 '移到資料夾「' || mail.box_name(r.headers #>> '{then,move}') || '」',
                 CASE WHEN r.headers -> 'then' ? 'read' THEN '標成已讀取' END,
                 CASE WHEN r.headers -> 'then' ? 'flag' THEN '加旗標' END,
                 '加分類「' || (SELECT t.name FROM label AS t WHERE t.code = r.headers #>> '{then,tag}') || '」',
                 CASE WHEN r.headers -> 'then' ? 'delete' THEN '刪除' END))::text AS action_text,
       (COALESCE(r.headers -> 'when', '{}'::jsonb))::jsonb AS rule_terms,
       (r.headers #>> '{when,sender}')::text AS when_sender,
       (r.headers #>> '{when,recipient}')::text AS when_recipient,
       (r.headers #>> '{when,subject}')::text AS when_subject,
       (r.headers #>> '{when,body}')::text AS when_body,
       (r.headers #>> '{when,without}')::text AS when_without,
       (COALESCE(r.headers #> '{when,attachment}' = 'true'::jsonb, false))::boolean AS when_attachment,
       (COALESCE(r.headers #> '{then,move}' <> 'null'::jsonb, false))::boolean AS then_move,
       (COALESCE(r.headers #> '{then,read}' <> 'null'::jsonb, false))::boolean AS then_read,
       (COALESCE(r.headers #> '{then,flag}' <> 'null'::jsonb, false))::boolean AS then_flag,
       (COALESCE(r.headers #> '{then,tag}' <> 'null'::jsonb, false))::boolean AS then_tag,
       (COALESCE(r.headers #> '{then,delete}' <> 'null'::jsonb, false))::boolean AS then_delete,
       NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result,
       NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM mail.mail AS r
 WHERE r.type = 'rule'
UNION ALL
-- 簽名
SELECT ('signature')::text AS type,
       (s.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text, NULL::text AS subject, NULL::text AS "from",
       NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text, NULL::text AS cc_text,
       NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text,
       (s.updated_at)::timestamp with time zone AS created_at,
       NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text,
       NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text,
       (s.text)::text AS text,
       (s.html)::text AS html,
       NULL::text AS screen_html, NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id,
       NULL::integer AS attempt, NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text,
       NULL::text AS all_text, NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag,
       NULL::text AS tag, NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached,
       NULL::uuid AS file_id, NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type,
       NULL::boolean AS editable, NULL::bigint AS "position", NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count,
       NULL::boolean AS is_fixed, NULL::text AS icon, NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text,
       NULL::text AS action_text, NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body,
       NULL::text AS when_without, NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag,
       NULL::boolean AS then_delete, NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what,
       NULL::text AS result, NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts,
       NULL::jsonb AS recent
  FROM mail.mail AS s
 WHERE s.type = 'signature'
UNION ALL
-- 分類
SELECT ('tag')::text AS type,
       NULL::uuid AS id, NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text,
       (t.name)::text AS subject,
       NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text,
       NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text, NULL::timestamp with time zone AS created_at, NULL::text AS created_text,
       NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text, NULL::text AS about_text,
       NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text, NULL::text AS html, NULL::text AS screen_html, NULL::text AS quote_html,
       NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt, NULL::uuid AS source_id,
       NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text, NULL::text AS again_text,
       NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag,
       (t.code)::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       (t."position")::bigint AS "position",
       NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon,
       NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms,
       NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment,
       NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key,
       NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result, NULL::text AS go_code,
       NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM label AS t
UNION ALL
-- 寫信時選得到的人：公司人員和往來過的信箱
SELECT ('person')::text AS type,
       (md5('mail.person.' || lower(d.address)))::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text, NULL::text AS subject, NULL::text AS "from",
       NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text, NULL::text AS cc_text,
       NULL::text AS bcc_text,
       (COALESCE(d.name, ''))::text AS who_text,
       (d.address)::text AS address_text,
       NULL::timestamp with time zone AS created_at, NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text,
       NULL::text AS find_text, NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text, NULL::text AS html,
       NULL::text AS screen_html, NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id,
       NULL::integer AS attempt, NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text,
       NULL::text AS all_text, NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag,
       NULL::text AS tag, NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached,
       NULL::uuid AS file_id, NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type,
       NULL::boolean AS editable,
       (d."position")::bigint AS "position",
       NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon,
       NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms,
       NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment,
       NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key,
       NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result, NULL::text AS go_code,
       NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM (
        SELECT e.*, (row_number() OVER (ORDER BY e.part, e.name, e.staff_id, e.contact_id))::integer AS position
          FROM (SELECT DISTINCT ON (lower(a.address)) a.*
                  FROM (SELECT 1 AS part, p.name::text AS name, p.email::text AS address, p.id AS staff_id, NULL::uuid AS contact_id
                          FROM principal.vw_principal AS p
                         WHERE p.type = 'user' AND p.state = 'ready' AND p.email LIKE '%@%'
                        UNION ALL
                        SELECT 2, COALESCE(c.name, c.address), c.address, NULL::integer, (md5('mail.contact.' || c.address))::uuid
                          FROM (
                        SELECT DISTINCT ON (lower(o.address)) lower(o.address) AS address, o.name, s.created_at AS at
                          FROM (
                                SELECT m.created_at, x.one
                                  FROM mail.mail AS m
                                 CROSS JOIN LATERAL unnest(ARRAY[m.sender::text] || COALESCE(m.recipients, '{}') || COALESCE(m.cc, '{}')) AS x(one)
                                 WHERE m.type = 'received'
                                UNION ALL
                                SELECT m.created_at, x.one
                                  FROM mail.mail AS m
                                 CROSS JOIN LATERAL unnest(COALESCE(m.recipients, '{}') || COALESCE(m.cc, '{}') || COALESCE(m.bcc, '{}')) AS x(one)
                                 WHERE m.type = 'mail' AND m.account_id IS NOT NULL) AS s
                         CROSS JOIN LATERAL (
                                SELECT btrim(COALESCE(substring(s.one FROM '<([^<>]+)>'), s.one)) AS address,
                                       CASE WHEN s.one ~ '<[^<>]+>' THEN NULLIF(btrim(regexp_replace(s.one, '\s*<[^<>]*>\s*$', ''), ' "'), '') END AS name) AS o
                         WHERE o.address ~ '^[^\s@<>]+@[^\s@<>]+$'
                         ORDER BY lower(o.address), o.name IS NULL, s.created_at DESC) AS c) AS a
                 ORDER BY lower(a.address), a.part, a.name, a.staff_id, a.contact_id) AS e) AS d
UNION ALL
-- 一封信的「⋯」裡「分類」底下列的分類
SELECT ('letter_tag')::text AS type, NULL::uuid AS id, (m.id)::uuid AS mail_id, NULL::text AS kind,
       (CASE WHEN t.code = ANY (string_to_array(m.tag, ' ')) THEN 'on' ELSE 'off' END)::text AS state, NULL::text AS state_text, (t.name)::text AS subject,
       NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text,
       NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text, NULL::timestamp with time zone AS created_at,
       NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text,
       NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text, NULL::text AS html, NULL::text AS screen_html,
       NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt,
       NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text,
       NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag, (t.code)::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id, NULL::integer AS file_count, NULL::integer AS file_size,
       NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable, (t."position")::bigint AS "position",
       NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon,
       NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms,
       NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without,
       NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag,
       NULL::boolean AS then_delete, NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result,
       NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM shown AS m
 CROSS JOIN label AS t
 WHERE m.type IN ('received', 'sent', 'draft')
   AND m.box <> 'gone'
UNION ALL
-- 一封信的「移動到」底下列的信件匣
SELECT ('letter_box')::text AS type, NULL::uuid AS id, (m.id)::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text,
       (b.name)::text AS subject, NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to,
       NULL::text AS recipient_text, NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text,
       NULL::timestamp with time zone AS created_at, NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text,
       NULL::text AS mark_text, NULL::text AS find_text, NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text,
       NULL::text AS html, NULL::text AS screen_html, NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers,
       NULL::integer AS sender_id, NULL::integer AS attempt, NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text,
       NULL::text AS answer_bcc_text, NULL::text AS all_text, NULL::text AS again_text, NULL::text AS forward_text, (b.code)::text AS box, NULL::text AS box_text,
       NULL::text AS flag, NULL::text AS tag, NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       (b."position")::bigint AS "position", NULL::text AS count_text, (b.depth)::integer AS depth, NULL::text AS trail, NULL::integer AS child_count,
       NULL::boolean AS is_fixed, (b.icon)::text AS icon, NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text,
       NULL::text AS action_text, NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body,
       NULL::text AS when_without, NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag,
       NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what,
       NULL::text AS result, NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts,
       NULL::jsonb AS recent
  FROM shown AS m
  JOIN place AS b ON b.movable AND b.code <> m.box
 WHERE m.type IN ('received', 'sent')
   AND m.box <> 'gone'
UNION ALL
-- 還沒讀的信
SELECT ('unread')::text AS type,
       (m.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text, NULL::text AS subject, NULL::text AS "from",
       NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text, NULL::text AS cc_text,
       NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text, NULL::timestamp with time zone AS created_at, NULL::text AS created_text, NULL::text AS part_text,
       NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text, NULL::text AS about_text, NULL::text AS spoken_text,
       NULL::text AS steps_text, NULL::text AS text, NULL::text AS html, NULL::text AS screen_html, NULL::text AS quote_html, NULL::jsonb AS images,
       NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt, NULL::uuid AS source_id, NULL::uuid AS draft_id,
       NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text, NULL::text AS again_text, NULL::text AS forward_text,
       (m.box)::text AS box,
       NULL::text AS box_text, NULL::text AS flag, NULL::text AS tag, NULL::text[] AS tag_codes, NULL::text[] AS tag_names,
       NULL::text AS attached, NULL::uuid AS file_id, NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text,
       NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable, NULL::bigint AS "position", NULL::text AS count_text, NULL::integer AS depth,
       NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon, NULL::text AS blank_text, NULL::boolean AS read_all,
       NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient,
       NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read,
       NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key, NULL::numeric AS amount, NULL::text AS part,
       NULL::text AS level, NULL::text AS what, NULL::text AS result, NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit,
       NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM shown AS m
 WHERE m.type = 'received'
   AND m.state = 'unread'
   AND m.box <> 'gone'
UNION ALL
-- 寫信視窗打開時要帶的內容
SELECT ('compose')::text AS type,
       NULL::uuid AS id,
       (c.id)::uuid AS mail_id,
       (c.kind)::text AS kind,
       NULL::text AS state, NULL::text AS state_text,
       (c.subject)::text AS subject,
       NULL::text AS "from", NULL::text[] AS recipients, NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text,
       NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text, NULL::timestamp with time zone AS created_at, NULL::text AS created_text,
       NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text, NULL::text AS about_text,
       NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text,
       (c.html)::text AS html,
       NULL::text AS screen_html,
       (c.quote_html)::text AS quote_html,
       NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt, NULL::uuid AS source_id,
       (c.draft_id)::uuid AS draft_id,
       (c.to_text)::text AS answer_text,
       (c.cc_text)::text AS answer_cc_text,
       (c.bcc_text)::text AS answer_bcc_text,
       NULL::text AS all_text, NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag,
       NULL::text AS tag, NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached,
       (c.file_id)::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       NULL::bigint AS "position", NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed,
       NULL::text AS icon, NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text,
       NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without,
       NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete,
       NULL::text AS key, NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result,
       NULL::text AS go_code, NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM (
        WITH mine AS (
            SELECT p.email::text AS address
              FROM principal.vw_principal AS p
             WHERE p.type = 'user' AND p.id = NULLIF(current_setting('app.account_id', true), '')::int
        ), sign AS (
            SELECT '<div><br></div>' || s.html AS html
              FROM mail.mail AS s
             WHERE s.type = 'signature' AND COALESCE(s.html, '') <> ''
             LIMIT 1
        )
        SELECT NULL::uuid AS id, 'new'::text AS kind, ''::text AS to_text, ''::text AS cc_text, ''::text AS bcc_text, ''::text AS subject, ''::text AS quote_html, NULL::uuid AS file_id,
               (SELECT g.html FROM sign AS g) AS html, NULL::uuid AS draft_id
        UNION ALL
        SELECT l.id,
               k.kind,
               CASE k.kind WHEN 'reply' THEN array_to_string(mail.address_list(ARRAY[l.answer_text], (SELECT o.address FROM mine AS o)), ', ')
                           WHEN 'all' THEN array_to_string(mail.address_list(ARRAY[l.all_text], (SELECT o.address FROM mine AS o)), ', ')
                           WHEN 'draft' THEN COALESCE(l.answer_text, '')
                           ELSE ''
               END,
               CASE k.kind WHEN 'all' THEN array_to_string(mail.address_list(ARRAY[l.answer_cc_text], (SELECT o.address FROM mine AS o)), ', ')
                           WHEN 'draft' THEN COALESCE(l.answer_cc_text, '')
                           ELSE ''
               END,
               CASE k.kind WHEN 'draft' THEN COALESCE(l.answer_bcc_text, '') ELSE '' END,
               COALESCE(CASE k.kind WHEN 'forward' THEN l.forward_text WHEN 'draft' THEN l.subject ELSE l.again_text END, ''),
               COALESCE(l.quote_head || mail.quoted(l.quote_id), ''),
               CASE WHEN k.kind IN ('forward', 'draft') THEN l.file_id END,
               CASE k.kind WHEN 'draft' THEN l.screen_html ELSE (SELECT g.html FROM sign AS g) END,
               CASE k.kind WHEN 'draft' THEN l.id END
          FROM post AS l
         CROSS JOIN (VALUES ('reply'), ('all'), ('forward'), ('draft')) AS k(kind)
         WHERE (k.kind IN ('reply', 'all') AND l.type = 'received')
            OR (k.kind = 'forward' AND l.type IN ('received', 'sent'))
            OR (k.kind = 'draft' AND l.type = 'draft')) AS c
UNION ALL
-- 排著要寄的信
SELECT ('queue')::text AS type,
       (q.id)::uuid AS id,
       NULL::uuid AS mail_id, NULL::text AS kind, NULL::text AS state, NULL::text AS state_text,
       (q.subject)::text AS subject,
       (q."from")::text AS "from",
       (q.recipients)::text[] AS recipients,
       (q.cc)::text[] AS cc,
       (q.bcc)::text[] AS bcc,
       (q.reply_to)::text[] AS reply_to,
       NULL::text AS recipient_text, NULL::text AS cc_text, NULL::text AS bcc_text, NULL::text AS who_text, NULL::text AS address_text,
       (q.created_at)::timestamp with time zone AS created_at,
       NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text,
       NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text,
       (q.html)::text AS html,
       NULL::text AS screen_html, NULL::text AS quote_html,
       (q.images)::jsonb AS images,
       (q.attachments)::jsonb AS attachments,
       (q.headers)::jsonb AS headers,
       (q.sender_id)::integer AS sender_id,
       (q.attempt)::integer AS attempt,
       NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text,
       NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag, NULL::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       (q."position")::bigint AS "position",
       NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed, NULL::text AS icon,
       NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text, NULL::jsonb AS rule_terms,
       NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without, NULL::boolean AS when_attachment,
       NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete, NULL::text AS key,
       NULL::numeric AS amount, NULL::text AS part, NULL::text AS level, NULL::text AS what, NULL::text AS result, NULL::text AS go_code,
       NULL::text AS trend_name, NULL::text AS trend_unit, NULL::text AS trend_who, NULL::jsonb AS facts, NULL::jsonb AS recent
  FROM (
        SELECT e.*, (row_number() OVER (ORDER BY e.created_at, e.id))::integer AS position
          FROM every AS e
         WHERE e.state = 'queued' AND e.sender_id IS NOT NULL) AS q
UNION ALL
-- 監控台要用的寄信紀錄
SELECT (w.type)::text AS type,
       NULL::uuid AS id,
       (w.id)::uuid AS mail_id,
       NULL::text AS kind, (w.state)::text AS state, NULL::text AS state_text, NULL::text AS subject, NULL::text AS "from", NULL::text[] AS recipients,
       NULL::text[] AS cc, NULL::text[] AS bcc, NULL::text[] AS reply_to, NULL::text AS recipient_text, NULL::text AS cc_text, NULL::text AS bcc_text,
       (w.who)::text AS who_text,
       NULL::text AS address_text,
       (w.at)::timestamp with time zone AS created_at,
       NULL::text AS created_text, NULL::text AS part_text, NULL::text AS brief_text, NULL::text AS preview_text, NULL::text AS mark_text, NULL::text AS find_text,
       NULL::text AS about_text, NULL::text AS spoken_text, NULL::text AS steps_text, NULL::text AS text, NULL::text AS html, NULL::text AS screen_html,
       NULL::text AS quote_html, NULL::jsonb AS images, NULL::jsonb AS attachments, NULL::jsonb AS headers, NULL::integer AS sender_id, NULL::integer AS attempt,
       NULL::uuid AS source_id, NULL::uuid AS draft_id, NULL::text AS answer_text, NULL::text AS answer_cc_text, NULL::text AS answer_bcc_text, NULL::text AS all_text,
       NULL::text AS again_text, NULL::text AS forward_text, NULL::text AS box, NULL::text AS box_text, NULL::text AS flag, NULL::text AS tag,
       NULL::text[] AS tag_codes, NULL::text[] AS tag_names, NULL::text AS attached, NULL::uuid AS file_id,
       NULL::integer AS file_count, NULL::integer AS file_size, NULL::text AS size_text, NULL::text AS content, NULL::text AS content_type, NULL::boolean AS editable,
       NULL::bigint AS "position", NULL::text AS count_text, NULL::integer AS depth, NULL::text AS trail, NULL::integer AS child_count, NULL::boolean AS is_fixed,
       NULL::text AS icon, NULL::text AS blank_text, NULL::boolean AS read_all, NULL::boolean AS movable, NULL::text AS rule_text, NULL::text AS action_text,
       NULL::jsonb AS rule_terms, NULL::text AS when_sender, NULL::text AS when_recipient, NULL::text AS when_subject, NULL::text AS when_body, NULL::text AS when_without,
       NULL::boolean AS when_attachment, NULL::boolean AS then_move, NULL::boolean AS then_read, NULL::boolean AS then_flag, NULL::boolean AS then_tag, NULL::boolean AS then_delete,
       (w.key)::text AS key,
       (w.amount)::numeric AS amount,
       (w.part)::text AS part,
       (w.level)::text AS level,
       (w.what)::text AS what,
       (w.result)::text AS result,
       (w.go_code)::text AS go_code,
       (w.trend_name)::text AS trend_name,
       (w.trend_unit)::text AS trend_unit,
       (w.trend_who)::text AS trend_who,
       (w.facts)::jsonb AS facts,
       (w.recent)::jsonb AS recent
  FROM (
        WITH lately AS (
            SELECT l.id,
                   l.template_variables AS said,
                   array_to_string(l.recipients, '、') AS recipient,
                   COALESCE(regexp_replace(message_template.render(l.subject, COALESCE(l.template_variables, '{}'::jsonb), false), '^：', ''), '沒有主旨') AS title,
                   k.level,
                   l.created_at
              FROM mail.mail AS l
              LEFT JOIN message_template.message_template AS k ON k.type = 'letter' AND k.code = l.template_id AND k.is_default
             WHERE l.type = 'mail' AND l.account_id IS NULL AND l.created_at > now() - interval '60 days'
        ), done AS (
            SELECT DISTINCT ON (l.id) l.id, r.created_at AS at, r.attempt, r.sender_id
              FROM lately AS l
              JOIN mail.mail AS r ON r.mail_id = l.id AND r.type = 'result' AND r.outcome = 'sent'
             ORDER BY l.id, r.attempt
        ), turned AS (
            SELECT d.id, d.at, x.from_name, x.reason, COALESCE(n.name, n.type, '已刪除的寄件服務') AS to_name
              FROM done AS d
              JOIN LATERAL (
                    SELECT COALESCE(s.name, s.type, '已刪除的寄件服務') AS from_name,
                           COALESCE(NULLIF(concat_ws(' ', (r.status_code)::text, COALESCE(r.response ->> 'error', r.response ->> 'message', r.response #>> '{}')), ''), '沒有寫原因') AS reason
                      FROM mail.mail AS r
                      LEFT JOIN sender.vw_sender AS s ON s.id = r.sender_id
                     WHERE r.mail_id = d.id AND r.type = 'result' AND r.outcome = 'rejected' AND r.attempt < d.attempt AND r.sender_id IS DISTINCT FROM d.sender_id
                     ORDER BY r.attempt DESC LIMIT 1) AS x ON true
              LEFT JOIN sender.vw_sender AS n ON n.id = d.sender_id
        ), stuck AS (
            SELECT l.id, v.state, v.state_text,
                   COALESCE((SELECT max(r.created_at) FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type IN ('start', 'result')), l.created_at) AS at
              FROM lately AS l
              JOIN every AS v ON v.id = l.id AND v.state IN ('rejected', 'uncertain')
        )
        SELECT 'mark'::character varying(10) AS type,
               m.key::character varying(20) AS key,
               m.at,
               m.amount,
               m.who,
       NULL::uuid AS id,
       NULL::character varying(20) AS part,
       NULL::character varying(10) AS level,
       NULL::text AS what,
       NULL::text AS result,
       NULL::character varying(50) AS go_code,
       NULL::text AS trend_name,
       NULL::character varying(10) AS trend_unit,
       NULL::character varying(20) AS trend_key,
       NULL::text AS trend_who,
       NULL::jsonb AS facts,
       NULL::jsonb AS recent,
       NULL::text AS state
          FROM (SELECT 'sent', d.at, 1::numeric, l.recipient FROM done AS d JOIN lately AS l ON l.id = d.id
                UNION ALL
                SELECT 'wait', d.at, round(extract(epoch FROM d.at - l.created_at)), l.recipient FROM done AS d JOIN lately AS l ON l.id = d.id WHERE d.attempt IS NOT NULL
                UNION ALL
                SELECT 'stuck', s.at, 1, l.recipient FROM stuck AS s JOIN lately AS l ON l.id = s.id
                UNION ALL
                SELECT 'turned', t.at, 1, l.recipient FROM turned AS t JOIN lately AS l ON l.id = t.id
                UNION ALL
                SELECT 'letters', d.at, 1, l.recipient FROM done AS d JOIN lately AS l ON l.id = d.id WHERE l.level IS NOT NULL) AS m(key, at, amount, who)
        UNION ALL
        SELECT 'event',
               e.key,
               e.at,
       NULL,
               e.who,
               l.id,
               e.part,
               e.level,
               e.what,
               e.result,
               e.go_code,
               e.trend_name,
               e.trend_unit,
               e.key,
               e.trend_who,
               e.facts || jsonb_build_array(jsonb_build_array('收件人', l.recipient)),
               (SELECT jsonb_agg(jsonb_build_array(to_char(p.at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), p.text) ORDER BY p.at DESC, p.step DESC)
                  FROM (SELECT l.created_at AS at, 0 AS step, '排進來' AS text
                        UNION ALL
                        (SELECT r.created_at, r.attempt,
                                '第 ' || r.attempt || ' 次，' || COALESCE(n.name, n.type, '已刪除的寄件服務') || '：' ||
                                CASE r.outcome WHEN 'sent' THEN '已寄出'
                                     ELSE '被拒（' || COALESCE(NULLIF(concat_ws(' ', (r.status_code)::text, COALESCE(r.response ->> 'error', r.response ->> 'message', r.response #>> '{}')), ''), '沒有寫原因') || '）' END
                           FROM mail.mail AS r
                           LEFT JOIN sender.vw_sender AS n ON n.id = r.sender_id
                          WHERE r.mail_id = l.id AND r.type = 'result'
                          ORDER BY r.attempt DESC LIMIT 5)) AS p),
               (SELECT v.state FROM every AS v WHERE v.id = l.id)
          FROM lately AS l
          JOIN LATERAL (
                SELECT 'letters', 'security', l.created_at, l.level,
                       COALESCE(l.said ->> 'name', l.recipient), l.title, CASE v.state WHEN 'sent' THEN '已寄安全信' WHEN 'rejected' THEN '安全信寄不出去' WHEN 'uncertain' THEN '安全信不確定寄出了沒' ELSE '安全信排著等寄' END,
                       'manage-org-people', '寄給這個人的安全信', '封', l.recipient,
                       jsonb_build_array(jsonb_build_array('裝置', COALESCE(l.said ->> 'device', '—')), jsonb_build_array('地點', COALESCE(l.said ->> 'place', '—')), jsonb_build_array('IP', COALESCE(l.said ->> 'ip', '—')))
                  FROM every AS v WHERE l.level IS NOT NULL AND v.id = l.id
                UNION ALL
                SELECT 'stuck', 'mail', s.at, 'serious', l.title, s.state_text, CASE s.state WHEN 'rejected' THEN '還沒寄出，等重寄' ELSE '沒有收到結果，等確認要不要重寄' END,
                       'manage-mail-letters', '寄不出去的信', '封', NULL, '[]'::jsonb
                  FROM stuck AS s WHERE s.id = l.id
                UNION ALL
                SELECT 'turned', 'mail', t.at, 'notice', l.title, t.from_name || ' 寄不出去，改用 ' || t.to_name, '已寄出',
                       'manage-watch.settings', '改用下一個寄件服務', '次', NULL, jsonb_build_array(jsonb_build_array(t.from_name || ' 回的原因', t.reason), jsonb_build_array('改用', t.to_name))
                  FROM turned AS t WHERE t.id = l.id
               ) AS e(key, part, at, level, who, what, result, go_code, trend_name, trend_unit, trend_who, facts) ON true) AS w
) AS u;

COMMENT ON VIEW mail.vw_mail IS '寄信、收信和 WebMail 要看的每一樣東西，一樣一列，以 type 分種類。Kunigo.MailJob 寄 type 是 queue 的，照 position 的順序，用 sender_id 那一個寄件服務、第 attempt 次；event 庫的 watch.vw_watch 連過來讀 mark、event。';

COMMENT ON COLUMN mail.vw_mail.type IS 'mail＝Kunigo 排進來的信；received＝寄到人員公司信箱的信；sent＝人員在 WebMail 寄的信；draft＝一份還沒寄的草稿（received、sent、draft 永久刪除的不列）；file＝一個附件；box＝一個信件匣；rule＝一條收信規則（看得到的只有自己的）；signature＝一個人的簽名，還沒存過沒有這一列；tag＝一種分類，共六種；person＝寫信時選得到的一個信箱；unread＝一封還沒看過（或標成未讀取）的收到的信；compose＝寫信的表單一打開帶好的值，一種開法一列；queue＝一封排著、有寄件服務可試的信；mark＝最近 60 天寄信發生一次的一個時間點；event＝最近 60 天列進注意事項的一封信。 letter_tag 是一封信的分類選單的一項，letter_box 是一封信的「移動到」選單的一項。';

COMMENT ON COLUMN mail.vw_mail.id IS '[mail][received][sent][draft][queue][unread] 這封信（mail.mail 的 id）；[queue] 用 Resend 寄時當 Idempotency-Key，寄 SMTP 時放進 Message-Id。[file] 這個附件，下載、移除用。[rule] 這一條規則。[signature] 這一份簽名，存簽名時整列換掉。[box] 編號；自己開的資料夾是它在 mail.mail 的 id（改名、刪除、開子資料夾用）。[person] 這個信箱的編號。';

COMMENT ON COLUMN mail.vw_mail.mail_id IS '[compose] 從哪一封打開的：回覆、轉寄的是原信，打開草稿的是那份草稿；新寫的是空的。[event] 哪一封信。 [letter_tag][letter_box] 哪一封信。';

COMMENT ON COLUMN mail.vw_mail.kind IS '[compose] 怎麼開：new 新寫、reply 回覆、all 全部回覆（這兩種只有收到的信）、forward 轉寄（收到的、寄出的信）、draft 打開還沒寄出的草稿。';

COMMENT ON COLUMN mail.vw_mail.state IS '[mail][sent][event] queued 排著；sending 正在寄；sent 寄出；rejected 這一輪每一個寄件服務都回錯（原因在 state_text），管理員修好後重寄；uncertain 交出去之後沒有結果、過了時限，不知道寄出了沒，不自動重寄，由管理員決定。[received] unread 收信的人還沒看（或標成未讀取）、read 看過了。[draft] draft。 [letter_tag] 這封信有這一種分類是 on（按了拿掉），沒有是 off（按了加上）。';

COMMENT ON COLUMN mail.vw_mail.state_text IS '[mail][sent] 狀態，畫面上顯示的字：排著、寄出中、已寄出、被拒：<最後一個寄件服務回的原因>、不確定。[received] 未讀、已讀。[draft] 草稿。';

COMMENT ON COLUMN mail.vw_mail.subject IS '[mail][queue] 主旨；信沒寫就用範本的標題，換好變數。[received][sent][draft] 主旨，照信上寫的、人員打的字。[file] 檔名。[box] 信件匣的名稱（例：收件匣、報價）。[tag] 分類的名稱（例：紅色類別）。[compose] 帶好的主旨：回覆、全部回覆前面加「RE: 」，轉寄加「FW: 」（已經有就不再加）；草稿是存著的；新寫是空字串。 [letter_tag] 分類的名稱（例：紅色類別）。[letter_box] 信件匣的名稱。';

COMMENT ON COLUMN mail.vw_mail."from" IS '[received][sent][draft] 寄件人，可寫成「名稱 <信箱>」。[queue] 寄件人：信自己寫的，沒有就用公司設定的通知信寄件人。';

COMMENT ON COLUMN mail.vw_mail.recipients IS '[queue] 收件人。';

COMMENT ON COLUMN mail.vw_mail.cc IS '[queue] 副本。';

COMMENT ON COLUMN mail.vw_mail.bcc IS '[queue] 密件副本。';

COMMENT ON COLUMN mail.vw_mail.reply_to IS '[queue] 回覆信箱。';

COMMENT ON COLUMN mail.vw_mail.recipient_text IS '[mail][received][sent][draft] 收件人，畫面上顯示的字：好幾個用「、」隔開。';

COMMENT ON COLUMN mail.vw_mail.cc_text IS '[received][sent][draft] 副本，畫面上顯示的字：好幾個用「、」隔開；沒有是空字串。';

COMMENT ON COLUMN mail.vw_mail.bcc_text IS '[sent][draft] 密件副本，畫面上顯示的字：好幾個用「、」隔開；沒有、收到的信是空字串。';

COMMENT ON COLUMN mail.vw_mail.who_text IS '[received] 寄件人的名字（「名字 <信箱>」只留名字），沒有名字的是信箱。[sent] 收件人。[draft] 收件人，還沒填是「（沒有收件者）」。[box] 這個信件匣的清單裡「對方」叫什麼：寄件備份、草稿是收件者，其他是寄件者（排序選單用）。[person] 名字：公司人員的名字，往來過的信箱是信上寫的名字（沒有名字的是信箱）。[mark] 收件人。[event] 清單上寫的名稱：安全信是人名，其他是信的主旨。';

COMMENT ON COLUMN mail.vw_mail.address_text IS '[received] 寄件人的信箱（只有信箱，不帶名稱）。[person] 信箱：選了這個建議填進去的。';

COMMENT ON COLUMN mail.vw_mail.created_at IS '[mail][sent][queue] 這封信寫進來的時刻；照它的先後寄。[received] 收到的時刻。[draft] 最後一次存的時刻。[file] 加進來的時刻。[signature] 最後一次存的時刻。[rule] 建立的時刻。[mark][event] 什麼時候發生的。';

COMMENT ON COLUMN mail.vw_mail.created_text IS '[mail][received][sent][draft] 排入時間（[received] 收到的時間），公司設定的時區，2026-12-14 14:30 的格式。';

COMMENT ON COLUMN mail.vw_mail.part_text IS '[received][sent][draft] 清單上分在哪一段：今天、昨天、本週、上週、更早（公司設定的時區，一週從週一開始）。';

COMMENT ON COLUMN mail.vw_mail.brief_text IS '[received][sent][draft] 清單上寫的時間（公司設定的時區）：今天的「下午 03:12」；昨天和本週的「(週一) 下午 03:12」；更早的「12/11 (週五)」；不是今年的「2025/12/11」。';

COMMENT ON COLUMN mail.vw_mail.preview_text IS '[received][sent][draft] 內文的開頭：換行、連續的空白併成一個空白，最多 120 個字。';

COMMENT ON COLUMN mail.vw_mail.mark_text IS '[sent] 清單上內文開頭前面寫的字：還沒寄出的寫狀態（排著、寄出中、被拒：<原因>、不確定）。[received][draft] 空字串。';

COMMENT ON COLUMN mail.vw_mail.find_text IS '[received][sent][draft] 搜尋比對的字：對方、主旨、內文接在一起。';

COMMENT ON COLUMN mail.vw_mail.about_text IS '[received][sent][draft] 清單上念出來的名稱（未讀之外）：對方、主旨（沒有寫「沒有主旨」）、時間、寄送的狀態、有附件、有旗標、每一種分類，用「，」接起來；看過之後清單上那一封換回這個。';

COMMENT ON COLUMN mail.vw_mail.spoken_text IS '[received][sent][draft] 清單上念出來的名稱：未讀的前面多「未讀，」，其他同 about_text。';

COMMENT ON COLUMN mail.vw_mail.steps_text IS '[mail] 寄送過程，畫面上顯示的字，每寄一次一行：第幾次、時間、用哪一個寄件服務、結果（已寄出、被拒和寄件服務回的原因、寄出中、沒有結果）；還沒寄過寫「還沒寄過」。';

COMMENT ON COLUMN mail.vw_mail.text IS '[received][sent][draft] 內文的純文字版（清單上內文的開頭、搜尋用）。[signature] 簽名的純文字版。';

COMMENT ON COLUMN mail.vw_mail.html IS '[queue] 交給寄件服務的內文：排進來那一刻照範本組好的，換好變數；人員在 WebMail 寫的照他寫的樣子；內文的圖寫成 cid:<名字>。[signature] 設定的編輯框裡的簽名。[compose] 內文一開始的樣子：先空一行再接簽名（格式和圖照設定的樣子），沒有簽名是空的；草稿是存著的內文。';

COMMENT ON COLUMN mail.vw_mail.screen_html IS '畫面上看的內文（html）：[mail] 換好變數、圖放進內文（data: 網址）；鎖住的變數（密碼、加入碼）不解開，寫成 ••••••••；連結的網址拿掉（裡面有按了就動作的網址，例：「不是我」）；沒有內文的是一句「這封信沒有留下內容」。[sent][received] 信照它的格式，圖是 data: 網址，拿掉會跑的東西（mail.screen）；只有純文字的是空的，畫面照純文字顯示。[draft] 寫信的編輯框裡的內文。';

COMMENT ON COLUMN mail.vw_mail.quote_html IS '[received][sent] 回覆、轉寄這封信時接在內文下面的原信（html）：從靠左的圖下面開始，一條線，寄件者、寄件日期、收件者、副本（原信有副本才有）、主旨各一行，空一行，原信照它的格式（整份文件只取樣式和 body 裡面的內容；只有純文字的跳脫之後換行改成 <br>）。[draft] 它回覆、轉寄的那一封信的這一段；那封信不在了、新寫的草稿是空的。[compose] 接在內文下面的原信；沒有原信的是空字串。';

COMMENT ON COLUMN mail.vw_mail.images IS '[queue] 內文用到的圖，一張一個元素 {"cid", "content_type", "content"（base64）}，寄的時候夾在信裡、顯示在內文裡寫 cid: 的位置：範本的圖，和人員貼進內文的每一張圖。';

COMMENT ON COLUMN mail.vw_mail.attachments IS '[queue] 附件，一個一個元素，形狀照 Resend（filename、content 或 path、content_type）。';

COMMENT ON COLUMN mail.vw_mail.headers IS '[queue] 自訂信件標頭，一個標頭一個鍵。';

COMMENT ON COLUMN mail.vw_mail.sender_id IS '[queue] 這一次要用的寄件服務（vw_sender 的 id）：這一輪還沒回錯、拿得來寄的寄件服務（vw_sender 的 usable）裡 position 最前面的那一個。';

COMMENT ON COLUMN mail.vw_mail.attempt IS '[queue] 這一次是第幾次寄：寫 start、result 時用它。';

COMMENT ON COLUMN mail.vw_mail.source_id IS '[draft] 回覆、轉寄的是哪一封信；新寫的是空的。[box] 自己開的資料夾的上一層資料夾，最上層的、固定的是空的。';

COMMENT ON COLUMN mail.vw_mail.draft_id IS '[compose] 打開草稿的：存回哪一份草稿；其他是空的，第一次存時才開。';

COMMENT ON COLUMN mail.vw_mail.answer_text IS '[received] 回覆這封信時的收件人：信上寫的回覆信箱（好幾個用逗號接起來），沒有就是寄件人的信箱（只有信箱，不帶名稱）。[draft] 草稿的收件人，好幾個用逗號接起來。[compose] 帶好的收件者，好幾個用「, 」接起來：回覆是原信的回覆信箱，全部回覆再加上原信的每一個收件者，都不含自己的公司信箱；草稿是存著的；新寫、轉寄是空字串。';

COMMENT ON COLUMN mail.vw_mail.answer_cc_text IS '[received] 全部回覆時的副本：這封信寫的每一個副本（只有信箱，不帶名稱），用逗號接起來。[draft] 草稿的副本，好幾個用逗號接起來。[compose] 帶好的副本：全部回覆是原信的副本（不含自己的公司信箱）；草稿是存著的；其他是空字串。';

COMMENT ON COLUMN mail.vw_mail.answer_bcc_text IS '[draft] 草稿的密件副本，好幾個用逗號接起來。[compose] 帶好的密件副本：草稿是存著的；其他是空字串。';

COMMENT ON COLUMN mail.vw_mail.all_text IS '[received] 全部回覆時的收件人：回覆的收件人，加上這封信寫的每一個收件人（只有信箱，不帶名稱），用逗號接起來。';

COMMENT ON COLUMN mail.vw_mail.again_text IS '[received] 回覆這封信時的主旨：前面加「RE: 」，已經有就不再加。';

COMMENT ON COLUMN mail.vw_mail.forward_text IS '[received][sent] 轉寄這封信時的主旨：前面加「FW: 」，已經有就不再加。';

COMMENT ON COLUMN mail.vw_mail.box IS '[received][sent][draft][unread] 這封信現在在哪一個信件匣：inbox 收件匣、drafts 草稿、sent 寄件備份、deleted 刪除的郵件、junk 垃圾郵件，或自己開的資料夾的 id；清單照它找。[box] 這個信件匣的代號：信在哪一個信件匣、搬信、規則的移到資料夾都寫它。[rule] 動作勾了移到資料夾：移到哪一個信件匣的代號；沒勾是空的。 [letter_box] 能搬去的信件匣的代號，搬的時候送它。';

COMMENT ON COLUMN mail.vw_mail.box_text IS '[received][sent][draft] 這封信現在在哪一個信件匣的名稱（搜尋所有信件匣時清單上寫的）。';

COMMENT ON COLUMN mail.vw_mail.flag IS '[received][sent][draft] 有旗標是 flag，沒有是空字串；篩「有旗標」照它。';

COMMENT ON COLUMN mail.vw_mail.tag IS '[received][sent][draft] 這封信的分類，一種一個代號，用空白隔開，照 red、orange、yellow、green、blue、purple 的順序；沒有是空字串；篩分類照它。[tag] 這一種分類的代號（mail.mail 的 tag、untag 寫在 outcome）。[rule] 動作勾了加分類：分類種類的代號；沒勾是空的。 [letter_tag] 這一種分類的代號，加上、拿掉的時候送它。';

COMMENT ON COLUMN mail.vw_mail.tag_codes IS '[received][sent][draft] 這封信有的分類的代號，照紅、橘、黃、綠、藍、紫的順序；跟 tag_names 一個對一個。';

COMMENT ON COLUMN mail.vw_mail.tag_names IS '[received][sent][draft] 這封信有的分類的名稱（例：紅色類別），跟 tag_codes 一個對一個。';

COMMENT ON COLUMN mail.vw_mail.attached IS '[received][sent][draft] 有附件寫 attached，沒有寫空字串；清單篩「有附件」照這一欄。';

COMMENT ON COLUMN mail.vw_mail.file_id IS '[received][sent][draft] 這封信的附件掛在哪一個編號下（[file] 的 file_id 一樣的就是它的附件）。[file] 這個檔掛在哪一個編號下。[compose] 帶著的附件掛在哪一個編號下：轉寄是原信的，第一次存時抄過來；草稿是它自己的；其他是空的。';

COMMENT ON COLUMN mail.vw_mail.file_count IS '[received][sent][draft] 有幾個附件。';

COMMENT ON COLUMN mail.vw_mail.file_size IS '[received][sent][draft] 附件合計幾個位元組。[file] 這個檔幾個位元組。';

COMMENT ON COLUMN mail.vw_mail.size_text IS '[file] 大小，畫面上顯示的字：不到 1MB 寫 KB（例：245 KB），其他寫 MB（例：1.2 MB）。';

COMMENT ON COLUMN mail.vw_mail.content IS '[file] 檔的內容（base64）。';

COMMENT ON COLUMN mail.vw_mail.content_type IS '[file] 檔的種類（例：application/pdf）；沒寫的是 application/octet-stream（下載時照它）。';

COMMENT ON COLUMN mail.vw_mail.editable IS '[file] 掛在一份還沒寄出的草稿下：能從草稿拿掉。';

COMMENT ON COLUMN mail.vw_mail."position" IS '[mail] 在畫面上的先後，新的在前。[box] 排第幾個：收件匣、草稿、寄件備份、刪除的郵件、垃圾郵件是 1 到 5，自己開的資料夾接在後面：同一層照名稱排，子資料夾排在上一層底下。[file] 同一封信、同一份草稿的附件裡排第幾個：照加進來的先後，同時加的照編號。[rule] 第幾條：照建立的先後，同時建的照編號；信進收件匣時也照這個順序比。[tag] 排第幾個，1 到 6。[person] 排第幾個：公司人員在前、往來過的信箱在後，各自照名字排。[queue] 第幾個寄：照寫進來的先後。 [letter_tag][letter_box] 由上往下的順序。';

COMMENT ON COLUMN mail.vw_mail.count_text IS '[box] 右邊寫的數字：收件匣、刪除的郵件、自己開的資料夾是幾封未讀（例：3）；草稿、垃圾郵件是裡面有幾封（例：[11]）；沒有是空字串。';

COMMENT ON COLUMN mail.vw_mail.depth IS '[box] 第幾層：固定的信件匣和最上層的資料夾是 0，子資料夾是上一層加 1。 [letter_box] 同 box。';

COMMENT ON COLUMN mail.vw_mail.trail IS '[box] 上面每一層資料夾的編號，由上往下用空白隔開；最上層、固定的是空字串（上面任何一層收起來，這一個就不列）。';

COMMENT ON COLUMN mail.vw_mail.child_count IS '[box] 底下有幾個子資料夾。';

COMMENT ON COLUMN mail.vw_mail.is_fixed IS '[box] 每個人都有的（mail 的 type 是 box 那幾列）是 true，自己開的資料夾是 false；左邊那一欄兩種分開列，中間是新增資料夾的輸入框。';

COMMENT ON COLUMN mail.vw_mail.icon IS '[box] 前面的圖示的名字（lucide）：自己開的資料夾是 folder。 [letter_box] 同 box。';

COMMENT ON COLUMN mail.vw_mail.blank_text IS '[box] 這個信件匣一封信也沒有時清單上寫的字。';

COMMENT ON COLUMN mail.vw_mail.read_all IS '[box] 右邊的「⋯」有「全部標成已讀取」：收件匣、垃圾郵件、自己開的資料夾。';

COMMENT ON COLUMN mail.vw_mail.movable IS '[box] 信能搬進來、規則能移到這裡：草稿以外的每一個。';

COMMENT ON COLUMN mail.vw_mail.rule_text IS '[rule] 畫面上「符合：」後面接的每個條件，用頓號接起來（例：寄件者包含「vendor.com」、有附件）。';

COMMENT ON COLUMN mail.vw_mail.action_text IS '[rule] 畫面上「動作：」後面接的每個動作，用頓號接起來（例：移到資料夾「報價」、標成已讀取）；資料夾刪掉時移到它的規則一起刪，不會移到不在的資料夾。';

COMMENT ON COLUMN mail.vw_mail.rule_terms IS '[rule] 條件，形狀同 mail.mail 的 headers 裡的 when；mail.rule_count 照它數現在符合幾封。[received] 從這封信「用寄件者建立規則」時表單帶好的條件：{"sender": 寄件人的信箱}，沒有信箱的是 {}。[sent][draft] {}。';

COMMENT ON COLUMN mail.vw_mail.when_sender IS '[rule] 寄件者包含；沒填是空的。';

COMMENT ON COLUMN mail.vw_mail.when_recipient IS '[rule] 收件者或副本包含；沒填是空的。';

COMMENT ON COLUMN mail.vw_mail.when_subject IS '[rule] 主旨包含；沒填是空的。';

COMMENT ON COLUMN mail.vw_mail.when_body IS '[rule] 內文包含；沒填是空的。';

COMMENT ON COLUMN mail.vw_mail.when_without IS '[rule] 不包含的文字（主旨和內文都沒有）；沒填是空的。';

COMMENT ON COLUMN mail.vw_mail.when_attachment IS '[rule] 條件勾了有附件。';

COMMENT ON COLUMN mail.vw_mail.then_move IS '[rule] 動作勾了移到資料夾（哪一個在 box）。';

COMMENT ON COLUMN mail.vw_mail.then_read IS '[rule] 動作勾了標成已讀取。';

COMMENT ON COLUMN mail.vw_mail.then_flag IS '[rule] 動作勾了加旗標。';

COMMENT ON COLUMN mail.vw_mail.then_tag IS '[rule] 動作勾了加分類（哪一種在 tag）。';

COMMENT ON COLUMN mail.vw_mail.then_delete IS '[rule] 動作勾了刪除。';

COMMENT ON COLUMN mail.vw_mail.key IS '[mark][event] 哪一件事：sent＝寄出；wait＝等了幾秒才寄出；stuck＝寄不出去；turned＝改用下一個寄件服務；letters＝寄出安全信。[event] 它的走勢算同一個 key 的 mark。';

COMMENT ON COLUMN mail.vw_mail.amount IS '[mark] 算多少：wait 是秒數，其他是 1。';

COMMENT ON COLUMN mail.vw_mail.part IS '[event] 屬於哪一種功能：security＝資安；mail＝寄信。';

COMMENT ON COLUMN mail.vw_mail.level IS '[event] serious＝嚴重；notice＝注意。';

COMMENT ON COLUMN mail.vw_mail.what IS '[event] 發生什麼事。';

COMMENT ON COLUMN mail.vw_mail.result IS '[event] 處理結果。';

COMMENT ON COLUMN mail.vw_mail.go_code IS '[event] 能處理它的那一頁在目錄上的代碼；在監控台的設定處理的是「設定」那顆按鈕的代碼。';

COMMENT ON COLUMN mail.vw_mail.trend_name IS '[event] 它的走勢叫什麼。';

COMMENT ON COLUMN mail.vw_mail.trend_unit IS '[event] 走勢的單位。';

COMMENT ON COLUMN mail.vw_mail.trend_who IS '[event] 走勢只算這個收件人的；空的是每個人都算。';

COMMENT ON COLUMN mail.vw_mail.facts IS '[event] 現況，一項一組：名稱、值。';

COMMENT ON COLUMN mail.vw_mail.recent IS '[event] 最近的事件，新的在上面，一件一組：時間、做了什麼。';

COMMENT ON COLUMN mail.vw_mail.changed_by IS '最後修改人員：最新的那一筆紀錄是誰做的；沒有紀錄是空的。';
COMMENT ON COLUMN mail.vw_mail.changed_text IS '最後修改時間：最新的那一筆紀錄是什麼時候，公司設定的時區，2026-12-14 14:30 的格式。';

GRANT SELECT ON mail.vw_mail TO kunigo, mailjob;
