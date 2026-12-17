-- 每一封信現在走到哪裡、要寄時交給寄件服務的內容，和畫面上寫的字（狀態、收件人、時間、寄的過程）；收到的信也在這裡，一封一列
-- type：mail 是 Kunigo 排進來的信；sent 是人員在 WebMail 寄的信；received 是寄到人員公司信箱的信；draft 是一份還沒寄的草稿；
--       file 是一個附件（一個一列）；box 是一個信件匣（收件匣、草稿、寄件備份、刪除的郵件、垃圾郵件，和自己開的資料夾，一個一列）；
--       signature 是一個人的簽名；rule 是一條收信規則；contact 是往來過的一個信箱（收件者的建議用）
-- 一輪：從寫進來（或管理員最後一次要重寄）開始算；這一輪裡被拒過的寄件服務不再試，照 position 換下一個
-- state：queued 排著（Worker 照 sender_id 寄）；sending 正在寄；sent 寄出；
--        rejected 這一輪每一個寄件服務都回錯，等管理員修好後重寄；uncertain 交出去之後沒有結果、過了時限，不自動重寄，由管理員決定
--        收到的信：unread 收信的人還沒看；read 看過了；草稿：draft
CREATE VIEW mail.vw_mail WITH (security_invoker = true) AS
WITH letter AS (
    SELECT m.*,
           COALESCE((SELECT max(r.created_at) FROM mail.mail AS r WHERE r.mail_id = m.id AND r.type = 'retry'), '-infinity') AS round_at
      FROM mail.mail AS m
     WHERE m.type = 'mail'
), step AS (
    SELECT l.id,
           (SELECT max(s.attempt) FROM mail.mail AS s WHERE s.mail_id = l.id AND s.type = 'start') AS last_attempt,
           EXISTS (SELECT 1 FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result' AND r.outcome = 'sent') AS sent,
           (SELECT max(s.expires_at) FROM mail.mail AS s
             WHERE s.mail_id = l.id AND s.type = 'start' AND s.created_at >= l.round_at
               AND NOT EXISTS (SELECT 1 FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result' AND r.attempt = s.attempt)) AS open_until,
           (SELECT s2.id FROM sender.sender AS s2
             WHERE s2.is_active
               AND NOT EXISTS (SELECT 1 FROM mail.mail AS r
                                WHERE r.mail_id = l.id AND r.type = 'result' AND r.outcome = 'rejected'
                                  AND r.sender_id = s2.id AND r.created_at >= l.round_at)
             ORDER BY s2.position, s2.id
             LIMIT 1) AS next_sender_id,
           (SELECT jsonb_agg(jsonb_build_object('attempt', r.attempt, 'sender_id', r.sender_id, 'outcome', r.outcome,
                                                'status_code', r.status_code, 'response', r.response, 'at', r.created_at)
                             ORDER BY r.attempt)
              FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result') AS results,
           EXISTS (SELECT 1 FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type = 'result' AND r.outcome = 'rejected' AND r.created_at >= l.round_at) AS refused
      FROM letter AS l
), mark AS (
    SELECT l.id,
           CASE
               WHEN st.sent OR l.status_code BETWEEN 200 AND 299 THEN 'sent'
               WHEN st.open_until > now() THEN 'sending'
               WHEN st.open_until IS NOT NULL THEN 'uncertain'
               -- 換 Worker 之前的信：寫著對方回覆、不是 2xx 的（包括沒有狀態碼只有錯誤的），當成被拒，不補寄
               WHEN (l.status_code IS NOT NULL OR l.response IS NOT NULL) AND l.round_at = '-infinity' THEN 'rejected'
               -- 這一輪被拒過、也沒有下一個能試的寄件服務；一個寄件服務都還沒設的，照樣排著等
               WHEN st.next_sender_id IS NULL AND st.refused THEN 'rejected'
               ELSE 'queued'
           END AS state,
           -- 換 Worker 之前的信，對方回的原因
           NULLIF(concat_ws(' ', (l.status_code)::text, COALESCE(l.response ->> 'error', l.response ->> 'message', l.response #>> '{}')), '') AS old_reason
      FROM letter AS l
      JOIN step AS st ON st.id = l.id
), tried AS (
    -- 每寄一次一列：第幾次、什麼時候、用哪一個寄件服務、結果；原因是寄件服務回的狀態碼和字
    SELECT s.mail_id, s.attempt, s.created_at, s.expires_at, r.outcome,
           COALESCE(n.name, n.type, '已刪除的寄件服務') AS sender_name,
           COALESCE(NULLIF(concat_ws(' ', (r.status_code)::text, COALESCE(r.response ->> 'error', r.response ->> 'message', r.response #>> '{}')), ''), '沒有寫原因') AS reason
      FROM mail.mail AS s
      LEFT JOIN mail.mail AS r ON r.mail_id = s.mail_id AND r.type = 'result' AND r.attempt = s.attempt
      LEFT JOIN sender.sender AS n ON n.id = s.sender_id
     WHERE s.type = 'start'
), every AS (
SELECT l.id,
       mk.state,
       st.next_sender_id AS sender_id,
       COALESCE(st.last_attempt, 0) + 1 AS attempt,
       COALESCE(l.sender, t.sender, b.sender) AS "from",
       l.recipients,
       l.cc,
       l.bcc,
       l.reply_to,
       -- 人員在 WebMail 寫的主旨照他打的字，不當成範本換變數
       CASE WHEN l.account_id IS NULL THEN message_template.render(COALESCE(l.subject, t.title), x.variables) ELSE l.subject::text END AS subject,
       v.html,
       -- 範本的圖照內文用到的代號找；人員在 WebMail 寫的信是內文裡的每一張圖
       CASE WHEN l.account_id IS NULL
            THEN (SELECT jsonb_agg(jsonb_build_object('cid', i.code, 'content_type', i.content_type, 'content', encode(i.content, 'base64')))
                    FROM message_template.message_template AS i
                   WHERE i.channel = 'image' AND i.is_active AND v.html LIKE '%cid:' || i.code || '%')
            ELSE w.images
       END AS images,
       v.variables,
       -- 交給寄件服務的附件：信自己帶的，加上掛在它那一份草稿下的每一個檔；沒有是空的
       (SELECT NULLIF(COALESCE(l.attachments, '[]'::jsonb)
                      || COALESCE(jsonb_agg(jsonb_build_object('filename', f.subject, 'content', f.attachments -> 0 ->> 'content', 'content_type', f.attachments -> 0 ->> 'content_type')
                                            ORDER BY f.created_at, f.id), '[]'::jsonb), '[]'::jsonb)
          FROM mail.mail AS f WHERE f.type = 'file' AND f.mail_id = l.mail_id) AS attachments,
       l.headers,
       l.template_id,
       st.results,
       l.created_at,
       array_to_string(l.recipients, '、') AS recipient_text,
       CASE mk.state
           WHEN 'sent' THEN '已寄出'
           WHEN 'sending' THEN '寄出中'
           WHEN 'uncertain' THEN '不確定'
           WHEN 'rejected' THEN '被拒：' || left(COALESCE(h.last_reason, mk.old_reason, '沒有寫原因'), 80)
           ELSE '排著'
       END AS state_text,
       to_char(l.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') AS created_text,
       COALESCE(h.lines,
                CASE WHEN l.status_code BETWEEN 200 AND 299 THEN '已寄出'
                     WHEN mk.old_reason IS NOT NULL THEN '被拒（' || mk.old_reason || '）'
                     ELSE '還沒寄過' END) AS steps_text,
       CASE WHEN l.account_id IS NULL THEN 'mail' ELSE 'sent' END AS type,
       l.text,
       l.mail_id AS draft_id,
       NULL::uuid AS source_id,
       -- 畫面上看的內文：鎖住的變數（密碼、加入碼）不解開，寫成遮住的字；圖放進內文；沒有內文的寫一句
       -- 人員在 WebMail 寫的信照寫的樣子（圖是 data: 網址），拿掉會跑的東西；以前只有純文字的是空的，畫面照純文字顯示
       CASE WHEN l.account_id IS NULL
            THEN COALESCE(regexp_replace(message_template.embed(message_template.render(COALESCE(l.html, t.html), y.variables)),
                                         '\shref\s*=\s*("[^"]*"|''[^'']*'')', '', 'gi'),
                          '<p style="margin:16px;font:14px/1.6 sans-serif;color:#6b6b68">這封信沒有留下內容</p>')
            ELSE mail.screen(l.html)
       END AS screen_html
  FROM letter AS l
  JOIN step AS st ON st.id = l.id
  JOIN mark AS mk ON mk.id = l.id
  LEFT JOIN LATERAL (
        SELECT string_agg(format('第 %s 次　%s　%s：%s', t.attempt, to_char(t.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'), t.sender_name,
                                 CASE WHEN t.outcome = 'sent' THEN '已寄出'
                                      WHEN t.outcome = 'rejected' THEN '被拒（' || t.reason || '）'
                                      WHEN t.expires_at > now() THEN '寄出中'
                                      ELSE '沒有結果' END), E'\n' ORDER BY t.attempt) AS lines,
               (array_agg(t.reason ORDER BY t.attempt DESC) FILTER (WHERE t.outcome = 'rejected'))[1] AS last_reason
          FROM tried AS t
         WHERE t.mail_id = l.id) AS h ON true
  LEFT JOIN LATERAL (
        SELECT t1.* FROM message_template.message_template AS t1
         WHERE t1.channel = 'email' AND l.template_id IS NOT NULL AND (t1.template_id = l.template_id OR t1.code = l.template_id)
         ORDER BY t1.html IS NULL, t1.code
         LIMIT 1) AS t ON true
  -- 公司資料：信裡的 {{{company}}}、{{{support}}}、{{{site}}} 和沒指定寄件人時的寄件人
  LEFT JOIN LATERAL (
        SELECT jsonb_strip_nulls(jsonb_build_object('company', c.name, 'support', c.support_email, 'site', c.site)) AS variables, c.sender
          FROM brand.vw_brand AS c
         ORDER BY c.id
         LIMIT 1) AS b ON true
 CROSS JOIN LATERAL (
        SELECT COALESCE(b.variables, '{}'::jsonb) || COALESCE(l.template_variables, '{}'::jsonb)
               || COALESCE(mail.pgp_sym_decrypt(l.secret, current_setting('app.mail_key'))::jsonb, '{}'::jsonb) AS variables) AS x
 CROSS JOIN LATERAL (
        -- 人員在 WebMail 寫的信：編輯框裡的 html（以前只有純文字的，跳脫之後換行改成 <br>），不當成範本換變數；圖換成 cid:，圖本身夾在信裡
        SELECT w0.html, w0.images
          FROM mail.inline(CASE WHEN l.account_id IS NOT NULL THEN COALESCE(l.html, mail.text_html(l.text)) END) AS w0) AS w
 CROSS JOIN LATERAL (
        -- Kunigo 排進來的信：信自己的 html 或範本換好變數；都沒有的，純文字跳脫之後換行改成 <br>
        SELECT x.variables,
               CASE WHEN l.account_id IS NULL
                    THEN COALESCE(message_template.render(COALESCE(l.html, t.html), x.variables), mail.text_html(l.text))
                    ELSE w.html
               END AS html) AS v
 CROSS JOIN LATERAL (
        -- 畫面上看的內文用的變數：沒鎖的照原樣；這封信有鎖住的變數時，內文裡公司資料和信本身都沒給值的那幾個就是鎖住的，換成遮住的字
        SELECT COALESCE(b.variables, '{}'::jsonb) || COALESCE(l.template_variables, '{}'::jsonb)
               || COALESCE((SELECT jsonb_object_agg(g.name, '••••••••')
                              FROM (SELECT DISTINCT (regexp_matches(COALESCE(l.html, t.html), '\{\{\{([A-Za-z0-9_]+)\}\}\}', 'g'))[1] AS name) AS g
                             WHERE l.secret IS NOT NULL AND NOT ((COALESCE(b.variables, '{}'::jsonb) || COALESCE(l.template_variables, '{}'::jsonb)) ? g.name)), '{}'::jsonb) AS variables) AS y
UNION ALL
SELECT m.id,
       k.state,
       NULL::integer,
       NULL::integer,
       m.sender,
       m.recipients,
       m.cc,
       m.bcc,
       m.reply_to,
       m.subject,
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
       to_char(m.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'),
       NULL::text,
       'received',
       m.text,
       NULL::uuid,
       NULL::uuid,
       -- 信的 html 版照它的格式顯示（信裡的圖是 data: 網址），拿掉會跑的東西；只有純文字版的是空的
       mail.screen(m.html)
  FROM mail.mail AS m
 CROSS JOIN LATERAL (SELECT mail.letter_state(m.id) AS state) AS k
 WHERE m.type = 'received'
UNION ALL
-- 草稿：還沒寄出的那幾份（寄出的那一份有一列 mail 指著它）；時間是最後一次存的時間
SELECT d.id,
       'draft',
       NULL::integer,
       NULL::integer,
       d.sender,
       d.recipients,
       d.cc,
       d.bcc,
       d.reply_to,
       d.subject,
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
       to_char(d.updated_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'),
       NULL::text,
       'draft',
       d.text,
       NULL::uuid,
       d.mail_id,
       -- 編輯框裡的內文；以前只有純文字的，跳脫之後換行改成 <br>
       COALESCE(d.html, mail.text_html(d.text))
  FROM mail.mail AS d
 WHERE d.type = 'draft'
   AND NOT EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = d.id)
), shown AS (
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
       left(btrim(regexp_replace(COALESCE(e.text, ''), '\s+', ' ', 'g')), 120) AS preview_text,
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
       CASE WHEN p.box IS NOT NULL AND (SELECT g.type FROM mail.mail AS g WHERE g.mail_id = e.id AND g.type IN ('flag', 'unflag') ORDER BY g.created_at DESC, g.id DESC LIMIT 1) = 'flag' THEN 'flag' ELSE '' END AS flag,
       CASE WHEN p.box IS NOT NULL
            THEN COALESCE((SELECT string_agg(c.code, ' ' ORDER BY c.position)
                             FROM (VALUES ('red', 1), ('orange', 2), ('yellow', 3), ('green', 4), ('blue', 5), ('purple', 6)) AS c(code, position)
                            WHERE (SELECT g.type FROM mail.mail AS g WHERE g.mail_id = e.id AND g.type IN ('tag', 'untag') AND g.outcome = c.code ORDER BY g.created_at DESC, g.id DESC LIMIT 1) = 'tag'), '')
            ELSE ''
       END AS tag,
       COALESCE(e.draft_id, e.id) AS file_id,
       n.file_count,
       n.file_size,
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
       -- 回覆、轉寄時接在內文下面的原信（html）：從靠左的圖下面開始，一條線，寄件者、寄件日期、收件者、副本（原信有副本才有）、主旨各一行，空一行，原信照它的格式（只有純文字的跳脫之後換行改成 <br>）
       CASE WHEN e.type IN ('received', 'sent')
            THEN concat('<div style="clear: both"><hr><div>',
                        '<b>寄件者:</b> ', mail.text_html(e."from"), '<br>',
                        '<b>寄件日期:</b> ', mail.text_html(e.created_text), '<br>',
                        '<b>收件者:</b> ', mail.text_html(e.recipient_text), '<br>',
                        '<b>副本:</b> ' || mail.text_html(NULLIF(array_to_string(e.cc, '、'), '')) || '<br>',
                        '<b>主旨:</b> ', mail.text_html(e.subject),
                        '</div><div><br></div><div>',
                        COALESCE(mail.inner(e.screen_html), mail.text_html(e.text)),
                        '</div></div>')
       END AS quote_html
  FROM every AS e
 CROSS JOIN LATERAL (SELECT (e.created_at AT TIME ZONE 'Asia/Taipei') AS at, (now() AT TIME ZONE 'Asia/Taipei')::date AS today) AS t0
 CROSS JOIN LATERAL (
        SELECT t0.at, t0.today, (t0.at)::date AS day, (date_trunc('week', (t0.today)::timestamp))::date AS week,
               CASE WHEN EXTRACT(hour FROM t0.at) < 12 THEN '上午' ELSE '下午' END AS half,
               (ARRAY['日', '一', '二', '三', '四', '五', '六'])[(EXTRACT(dow FROM t0.at))::integer + 1] AS weekday) AS t
 CROSS JOIN LATERAL (SELECT CASE WHEN e.type <> 'mail' THEN mail.letter_box(e.id, e.type) END AS box) AS p
 CROSS JOIN LATERAL (
        SELECT (count(*))::integer AS file_count, (COALESCE(sum(f.size), 0))::integer AS file_size
          FROM mail.mail AS f WHERE f.type = 'file' AND f.mail_id = COALESCE(e.draft_id, e.id)) AS n
)
SELECT s.* FROM shown AS s
UNION ALL
-- 附件：一個檔一列
SELECT f.id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, f.subject, NULL, NULL, NULL, NULL, NULL, NULL, NULL, f.created_at, NULL, NULL, NULL, NULL, 'file', NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, '', '', f.mail_id, NULL, f.size,
       CASE WHEN f.size < 1048576 THEN (GREATEST(1, round(f.size / 1024.0)))::text || ' KB' ELSE (round(f.size / 1048576.0, 1))::text || ' MB' END,
       f.attachments -> 0 ->> 'content',
       f.attachments -> 0 ->> 'content_type',
       NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
  FROM mail.mail AS f
 WHERE f.type = 'file'
UNION ALL
-- 簽名：一個人一列；screen_html 是編輯框裡的簽名（以前只有純文字的，跳脫之後換行改成 <br>），沒設是空字串
SELECT s.id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, s.updated_at, NULL, NULL, NULL, NULL, 'signature', s.text, NULL, NULL,
       COALESCE(s.html, mail.text_html(s.text)),
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, '', '', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
  FROM mail.mail AS s
 WHERE s.type = 'signature'
UNION ALL
-- 收信規則：一條一列，照建立的順序比；畫面上寫兩行：條件那一行（rule_text）、動作那一行（action_text）；條件和動作原樣在 headers，編輯時帶進表單
SELECT r.id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, r.headers, NULL, NULL, r.created_at, NULL, NULL, NULL, NULL, 'rule', NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, '', '', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL,
       concat_ws('、',
                 '寄件者包含「' || NULLIF(btrim(r.headers #>> '{when,sender}'), '') || '」',
                 '收件者或副本包含「' || NULLIF(btrim(r.headers #>> '{when,recipient}'), '') || '」',
                 '主旨包含「' || NULLIF(btrim(r.headers #>> '{when,subject}'), '') || '」',
                 '內文包含「' || NULLIF(btrim(r.headers #>> '{when,body}'), '') || '」',
                 '不包含「' || NULLIF(btrim(r.headers #>> '{when,without}'), '') || '」',
                 CASE WHEN r.headers #> '{when,attachment}' = 'true'::jsonb THEN '有附件' END),
       concat_ws('、',
                 '移到資料夾「' || mail.box_name(r.headers #>> '{then,move}') || '」',
                 CASE WHEN r.headers -> 'then' ? 'read' THEN '標成已讀取' END,
                 CASE WHEN r.headers -> 'then' ? 'flag' THEN '加旗標' END,
                 '加分類「' || CASE r.headers #>> '{then,tag}' WHEN 'red' THEN '紅色類別' WHEN 'orange' THEN '橘色類別' WHEN 'yellow' THEN '黃色類別'
                                                       WHEN 'green' THEN '綠色類別' WHEN 'blue' THEN '藍色類別' WHEN 'purple' THEN '紫色類別' END || '」',
                 CASE WHEN r.headers -> 'then' ? 'delete' THEN '刪除' END),
       NULL, NULL
  FROM mail.mail AS r
 WHERE r.type = 'rule'
UNION ALL
-- 往來過的信箱：收到的信的寄件者、收件者、副本，自己在 WebMail 寄的信的收件者、副本、密件副本；一個信箱（不分大小寫）一列，名字用最近一次寫的
SELECT (md5('mail.contact.' || a.address))::uuid, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, a.at, NULL, NULL, NULL, NULL, 'contact', NULL, NULL, NULL, NULL,
       COALESCE(a.name, a.address), NULL, NULL, NULL, NULL, concat_ws(' ', a.name, a.address), a.address, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, '', '', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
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
         ORDER BY lower(o.address), o.name IS NULL, s.created_at DESC) AS a
UNION ALL
-- 信件匣：固定的五個，和自己開的資料夾（同一層照名稱排，子資料夾接在上一層底下）；右邊寫的數字由這裡數
SELECT b.id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, b.name, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'box', NULL, NULL, b.parent, NULL,
       NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
       b.code, '', '', NULL, NULL, NULL, NULL, NULL, NULL,
       b.position,
       CASE WHEN b.code IN ('drafts', 'junk') THEN CASE WHEN c.total > 0 THEN '[' || c.total || ']' ELSE '' END
            WHEN b.code = 'sent' THEN ''
            ELSE CASE WHEN c.unread > 0 THEN (c.unread)::text ELSE '' END
       END,
       NULL, NULL, b.depth, b.trail, b.child_count, NULL, NULL, NULL, NULL
  FROM (
        SELECT (md5('mail.box.' || k.code))::uuid AS id, k.code, k.name, k.position, NULL::uuid AS parent, 0 AS depth, ''::text AS trail, 0 AS child_count
          FROM (VALUES ('inbox', '收件匣', 1), ('drafts', '草稿', 2), ('sent', '寄件備份', 3), ('deleted', '刪除的郵件', 4), ('junk', '垃圾郵件', 5)) AS k(code, name, position)
        UNION ALL
        SELECT t.id, (t.id)::text, t.name, 5 + (row_number() OVER (ORDER BY t.path, t.id))::integer, t.parent, t.depth, t.trail,
               (SELECT count(*) FROM mail.mail AS u WHERE u.type = 'folder' AND u.mail_id = t.id)::integer
          FROM (
                WITH RECURSIVE tree AS (
                    -- 最上層：沒有上一層，或上一層已經不在
                    SELECT g.id, g.subject::text AS name, NULL::uuid AS parent, ARRAY[g.subject::text] AS path, 0 AS depth, ''::text AS trail
                      FROM mail.mail AS g
                     WHERE g.type = 'folder'
                       AND NOT EXISTS (SELECT 1 FROM mail.mail AS u WHERE u.id = g.mail_id AND u.type = 'folder')
                    UNION ALL
                    SELECT g.id, g.subject::text, w.id, w.path || g.subject::text, w.depth + 1, ltrim(w.trail || ' ' || (w.id)::text)
                      FROM mail.mail AS g
                      JOIN tree AS w ON g.mail_id = w.id
                     WHERE g.type = 'folder' AND w.depth < 20)
                SELECT * FROM tree) AS t) AS b
  LEFT JOIN (
        SELECT o.box, count(*) AS total, count(*) FILTER (WHERE o.state = 'unread') AS unread
          FROM (
                SELECT mail.letter_box(m.id, 'received') AS box, mail.letter_state(m.id) AS state FROM mail.mail AS m WHERE m.type = 'received'
                UNION ALL
                SELECT mail.letter_box(m.id, 'sent'), 'sent' FROM mail.mail AS m WHERE m.type = 'mail' AND m.account_id IS NOT NULL
                UNION ALL
                SELECT 'drafts', 'draft' FROM mail.mail AS d
                 WHERE d.type = 'draft' AND NOT EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = d.id)) AS o
         GROUP BY o.box) AS c ON c.box = b.code;

COMMENT ON VIEW mail.vw_mail IS '每一封信現在走到哪裡、要交給寄件服務的內容，和畫面上寫的字；收到的信也一封一列。Worker 寄 state = queued 的，用 sender_id 那一個寄件服務、第 attempt 次。';

COMMENT ON COLUMN mail.vw_mail.id IS '這封信；用 Resend 寄時當 Idempotency-Key。';

COMMENT ON COLUMN mail.vw_mail.state IS '[received] unread 收信的人還沒看（或標成未讀取）、read 看過了；[draft] draft；其他的信：queued 排著；sending 正在寄；sent 寄出；rejected 這一輪每一個寄件服務都回錯（原因在 results），管理員修好後重寄；uncertain 交出去之後沒有結果、過了時限，不知道寄出了沒，不自動重寄，由管理員決定。';

COMMENT ON COLUMN mail.vw_mail.sender_id IS '下一個要試的寄件服務（sender.sender 的 id）；這一輪每一個都被拒了是空的。';

COMMENT ON COLUMN mail.vw_mail.attempt IS '下一次寄是第幾次；Worker 寫 start 時用它。';

COMMENT ON COLUMN mail.vw_mail."from" IS '寄件人，可寫成「名稱 <信箱>」；信沒寫用範本的，範本也沒寫用公司資料的通知信寄件人。';

COMMENT ON COLUMN mail.vw_mail.subject IS '主旨；信沒寫就用範本的標題，換好變數。人員在 WebMail 寫的照他打的字，不換變數。[file] 檔名；[box] 信件匣的名稱。';

COMMENT ON COLUMN mail.vw_mail.headers IS '自訂信件標頭，一個標頭一個鍵。[rule] 規則的條件和動作，形狀同 mail.mail 的 headers：{"when": {…}, "then": {…}}；編輯規則時照它帶進表單。';

COMMENT ON COLUMN mail.vw_mail.html IS '交給寄件服務的內文：[mail] 信自己的 html，沒有就用 template_id 對到的範本，換好變數；圖寫成 cid:<名字>。[sent] 人員在 WebMail 寫的樣子（不換變數），內文裡的圖換成 cid:<圖的 md5>；以前只有純文字的是 text 跳脫之後換行改成 <br>。其他種類是空的。';

COMMENT ON COLUMN mail.vw_mail.images IS '內文用到的圖，一張一個元素 {"cid", "content_type", "content"（base64）}，寄的時候夾在信裡、顯示在內文裡寫 cid: 的位置：[mail] 範本的圖；[sent] 人員貼進內文的每一張圖。';

COMMENT ON COLUMN mail.vw_mail.variables IS '範本變數：公司資料（company、support、site），連同解開的密碼、加入碼。';

COMMENT ON COLUMN mail.vw_mail.results IS '每一次寄的結果，一次一個元素 {"attempt", "sender_id", "outcome", "status_code", "response", "at"}。';

COMMENT ON COLUMN mail.vw_mail.created_at IS '這封信寫進來的時刻；照它的先後寄。[draft] 最後一次存的時刻；[file] 加進來的時刻。[signature] 最後一次存的時刻；[rule] 建立的時刻，規則照它的先後比；[contact] 最近一次往來的時刻。';

COMMENT ON COLUMN mail.vw_mail.recipient_text IS '收件人，畫面上顯示的字：好幾個用「、」隔開。';

COMMENT ON COLUMN mail.vw_mail.cc IS '副本；[received] 這封信寫的副本。';

COMMENT ON COLUMN mail.vw_mail.cc_text IS '[received][sent][draft] 副本，畫面上顯示的字：好幾個用「、」隔開；沒有是空字串。';

COMMENT ON COLUMN mail.vw_mail.bcc_text IS '[sent][draft] 密件副本，畫面上顯示的字：好幾個用「、」隔開；沒有、收到的信是空字串。';

COMMENT ON COLUMN mail.vw_mail.answer_cc_text IS '[received] 全部回覆時的副本：這封信寫的每一個副本（只有信箱，不帶名稱），用逗號接起來。[draft] 草稿的副本，好幾個用逗號接起來。';

COMMENT ON COLUMN mail.vw_mail.answer_bcc_text IS '[draft] 草稿的密件副本，好幾個用逗號接起來。';

COMMENT ON COLUMN mail.vw_mail.state_text IS '狀態，畫面上顯示的字：排著、寄出中、已寄出、被拒：<最後一個寄件服務回的原因>、不確定；[received] 未讀、已讀；[draft] 草稿。';

COMMENT ON COLUMN mail.vw_mail.created_text IS '排進來的時間（[received] 收到的時間），台北時間，2026-12-14 14:30 的格式。';

COMMENT ON COLUMN mail.vw_mail.steps_text IS '寄的過程，畫面上顯示的字，每寄一次一行：第幾次、時間、用哪一個寄件服務、結果（已寄出、被拒和寄件服務回的原因、寄出中、沒有結果）；還沒寄過寫「還沒寄過」。';

COMMENT ON COLUMN mail.vw_mail.type IS 'mail＝Kunigo 排進來的信（account_id 是空的）；sent＝人員在 WebMail 寄的信；received＝寄到人員公司信箱的信；draft＝一份還沒寄的草稿；file＝一個附件；box＝一個信件匣；signature＝一個人的簽名；rule＝一條收信規則；contact＝往來過的一個信箱。';

COMMENT ON COLUMN mail.vw_mail.text IS '[sent][received][draft] 內文的純文字版（清單上內文的開頭、搜尋用）。[signature] 簽名的純文字版。';

COMMENT ON COLUMN mail.vw_mail.who_text IS '對方，畫面上顯示的字：[received] 寄件人的名字（「名字 <信箱>」只留名字），沒有名字的是信箱；[draft] 收件人，還沒填是「（沒有收件者）」；其他的信是收件人。[contact] 信上寫的名字（「名字 <信箱>」的名字），沒有名字的是信箱。';

COMMENT ON COLUMN mail.vw_mail.part_text IS '清單上分在哪一段：今天、昨天、本週、上週、更早（台北時間，一週從週一開始）。';

COMMENT ON COLUMN mail.vw_mail.brief_text IS '清單上寫的時間（台北時間）：今天的「下午 03:12」；昨天和本週的「(週一) 下午 03:12」；更早的「12/11 (週五)」；不是今年的「2025/12/11」。';

COMMENT ON COLUMN mail.vw_mail.preview_text IS '內文的開頭：換行、連續的空白併成一個空白，最多 120 個字。';

COMMENT ON COLUMN mail.vw_mail.mark_text IS '清單上內文開頭前面寫的字：[sent] 還沒寄出的寫狀態（排著、寄出中、被拒：<原因>、不確定）；其他是空字串。';

COMMENT ON COLUMN mail.vw_mail.find_text IS '搜尋比對的字：對方、主旨、內文接在一起；[contact] 名字和信箱接在一起。';

COMMENT ON COLUMN mail.vw_mail.answer_text IS '[received] 回覆這封信時的收件人：信上寫的回覆信箱（好幾個用逗號接起來），沒有就是寄件人的信箱（只有信箱，不帶名稱）。[draft] 草稿的收件人，好幾個用逗號接起來。[contact] 信箱（小寫）。';

COMMENT ON COLUMN mail.vw_mail.again_text IS '[received] 回覆這封信時的主旨：前面加「RE: 」，已經有就不再加。';

COMMENT ON COLUMN mail.vw_mail.quote_text IS '[received][sent] 回覆、轉寄這封信時接在內文下面的原信：一條線，寄件者、寄件日期、收件者、副本（原信有副本才有）、主旨各一行，空一行，原信的內文。';

COMMENT ON COLUMN mail.vw_mail.draft_id IS '[sent] 從哪一份草稿寄出的；不是從草稿寄的是空的。';

COMMENT ON COLUMN mail.vw_mail.source_id IS '[draft] 回覆、轉寄的是哪一封信；新寫的是空的。[box] 自己開的資料夾的上一層資料夾，最上層的是空的。';

COMMENT ON COLUMN mail.vw_mail.all_text IS '[received] 全部回覆時的收件人：回覆的收件人，加上這封信寫的每一個收件人（只有信箱，不帶名稱），用逗號接起來。';

COMMENT ON COLUMN mail.vw_mail.forward_text IS '[received][sent] 轉寄這封信時的主旨：前面加「FW: 」，已經有就不再加。';

COMMENT ON COLUMN mail.vw_mail.box IS '[received][sent][draft] 這封信現在在哪一個信件匣：inbox 收件匣、drafts 草稿、sent 寄件備份、deleted 刪除的郵件、junk 垃圾郵件、gone 永久刪除，或自己開的資料夾的 id。[box] 這個信件匣的代號。其他種類是空的（規則移到哪一個信件匣在 headers），清單照這一欄找信才不會找到它們。';

COMMENT ON COLUMN mail.vw_mail.flag IS '[received][sent][draft] 有旗標是 flag，沒有是空字串。';

COMMENT ON COLUMN mail.vw_mail.tag IS '[received][sent][draft] 這封信的分類，一種一個代號，用空白隔開，照 red、orange、yellow、green、blue、purple 的順序；沒有是空字串。';

COMMENT ON COLUMN mail.vw_mail.file_id IS '[received][sent][draft] 這封信的附件掛在哪一個編號下（[file] 的 file_id 一樣的就是它的附件）。[file] 這個檔掛在哪一個編號下。';

COMMENT ON COLUMN mail.vw_mail.file_count IS '[received][sent][draft] 有幾個附件。';

COMMENT ON COLUMN mail.vw_mail.file_size IS '[received][sent][draft] 附件合計幾個位元組。[file] 這個檔幾個位元組。';

COMMENT ON COLUMN mail.vw_mail.screen_html IS '畫面上看的內文（html）：[mail] 換好變數、圖放進內文（data: 網址）；鎖住的變數（密碼、加入碼）不解開，寫成 ••••••••；連結的網址拿掉（裡面有按了就動作的網址，例：「不是我」）；沒有內文的是一句「這封信沒有留下內容」。[sent][received] 信照它的格式，圖是 data: 網址，拿掉會跑的東西（mail.screen）；只有純文字的是空的，畫面照純文字顯示。[draft] 寫信的編輯框裡的內文。[signature] 設定的編輯框裡的簽名，沒設是空字串。別種是空的。';

COMMENT ON COLUMN mail.vw_mail.size_text IS '[file] 大小，畫面上顯示的字：不到 1MB 寫 KB（例：245 KB），其他寫 MB（例：1.2 MB）。';

COMMENT ON COLUMN mail.vw_mail.content IS '[file] 檔的內容（base64）。';

COMMENT ON COLUMN mail.vw_mail.content_type IS '[file] 檔的種類（例：application/pdf）。';

COMMENT ON COLUMN mail.vw_mail."position" IS '[box] 排第幾個：收件匣、草稿、寄件備份、刪除的郵件、垃圾郵件是 1 到 5，自己開的資料夾接在後面：同一層照名稱排，子資料夾排在上一層底下。';

COMMENT ON COLUMN mail.vw_mail.count_text IS '[box] 右邊寫的數字：收件匣、刪除的郵件、自己開的資料夾是幾封未讀（例：3）；草稿、垃圾郵件是裡面有幾封（例：[11]）；沒有是空字串。';

COMMENT ON COLUMN mail.vw_mail.box_text IS '[received][sent][draft] 這封信現在在哪一個信件匣的名稱（搜尋所有信件匣時清單上寫的）；永久刪除的是空的。';

COMMENT ON COLUMN mail.vw_mail.scope IS '[received][sent][draft] 搜尋所有信件匣時找得到的是 all（永久刪除的不算）；其他是空的。';

COMMENT ON COLUMN mail.vw_mail.depth IS '[box] 第幾層：固定的信件匣和最上層的資料夾是 0，子資料夾是上一層加 1。';

COMMENT ON COLUMN mail.vw_mail.trail IS '[box] 上面每一層資料夾的編號，由上往下用空白隔開；最上層是空字串（上面任何一層收起來，這一個就不列）。';

COMMENT ON COLUMN mail.vw_mail.child_count IS '[box] 底下有幾個子資料夾。';

COMMENT ON COLUMN mail.vw_mail.rule_text IS '[rule] 畫面上「符合：」後面接的每個條件，用頓號接起來（例：寄件者包含「vendor.com」、有附件）。';

COMMENT ON COLUMN mail.vw_mail.action_text IS '[rule] 畫面上「動作：」後面接的每個動作，用頓號接起來（例：移到資料夾「報價」、標成已讀取）；資料夾刪掉時移到它的規則一起刪，不會移到不在的資料夾。';

COMMENT ON COLUMN mail.vw_mail.address_text IS '[received] 寄件人的信箱（只有信箱，不帶名稱）；「用寄件者建立規則」時帶進寄件者包含。';

COMMENT ON COLUMN mail.vw_mail.quote_html IS '[received][sent] 回覆、轉寄這封信時接在內文下面的原信（html）：從靠左的圖下面開始，一條線，寄件者、寄件日期、收件者、副本（原信有副本才有）、主旨各一行，空一行，原信照它的格式（整份文件只取樣式和 body 裡面的內容；只有純文字的跳脫之後換行改成 <br>）。寫信時接在編輯框下面看，寄出的信最後也帶這一段。';

GRANT SELECT ON mail.vw_mail TO kunigo;
