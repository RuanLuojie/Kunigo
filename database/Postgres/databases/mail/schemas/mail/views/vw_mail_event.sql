-- 監控台要用的寄信紀錄，最近 60 天：mark 是發生一次的一個時間點（長條圖、數字從它算）；event 是要注意的一封信
-- 只有 Kunigo 排進來的信，不含人員在 WebMail 寄的；鎖住的變數（密碼、加入碼）和信裡的連結不放進來
CREATE VIEW mail.vw_mail_event WITH (security_invoker = true) AS
WITH letter AS (
    SELECT l.id,
           l.template_id,
           l.template_variables AS said,
           array_to_string(l.recipients, '、') AS recipient,
           -- 主旨，前面的「Kunigo：」和公司名稱（這裡沒帶公司資料，換成空的）拿掉
           COALESCE(regexp_replace(message_template.render(COALESCE(l.subject, t.title), COALESCE(l.template_variables, '{}'::jsonb)), '^(Kunigo)?：', ''), '沒有主旨') AS title,
           l.template_id IN ('account_login_warning', 'account_device_request', 'account_device_added', 'account_logout_all', 'account_new_country') AS is_security,
           l.status_code BETWEEN 200 AND 299 AS old_sent,
           l.created_at
      FROM mail.mail AS l
      LEFT JOIN LATERAL (SELECT v.title FROM message_template.vw_mail_template AS v
                          WHERE v.code = l.template_id OR v.template_id = l.template_id
                          ORDER BY v.code LIMIT 1) AS t ON true
     WHERE l.type = 'mail' AND l.account_id IS NULL AND l.created_at > now() - interval '60 days'
), done AS (
    -- 寄出的那一次：一封信只算第一次寄出；換 Worker 之前寄出的沒有寄的過程，時間是排進來的時間
    SELECT DISTINCT ON (l.id) l.id, COALESCE(r.created_at, l.created_at) AS at, r.attempt, r.sender_id
      FROM letter AS l
      LEFT JOIN mail.mail AS r ON r.mail_id = l.id AND r.type = 'result' AND r.outcome = 'sent'
     WHERE r.id IS NOT NULL OR l.old_sent
     ORDER BY l.id, r.attempt
), turned AS (
    -- 前一個寄件服務拒絕、換下一個才寄出的
    SELECT d.id, d.at, x.from_name, x.reason, COALESCE(n.name, n.type, '已刪除的寄件服務') AS to_name
      FROM done AS d
      JOIN LATERAL (
            SELECT COALESCE(s.name, s.type, '已刪除的寄件服務') AS from_name,
                   COALESCE(NULLIF(concat_ws(' ', (r.status_code)::text, COALESCE(r.response ->> 'error', r.response ->> 'message', r.response #>> '{}')), ''), '沒有寫原因') AS reason
              FROM mail.mail AS r
              LEFT JOIN sender.sender AS s ON s.id = r.sender_id
             WHERE r.mail_id = d.id AND r.type = 'result' AND r.outcome = 'rejected' AND r.attempt < d.attempt AND r.sender_id IS DISTINCT FROM d.sender_id
             ORDER BY r.attempt DESC LIMIT 1) AS x ON true
      LEFT JOIN sender.sender AS n ON n.id = d.sender_id
), stuck AS (
    -- 現在寄不出去的：被拒、不確定；時間是最後一次寄的時間
    SELECT l.id, v.state, v.state_text,
           COALESCE((SELECT max(r.created_at) FROM mail.mail AS r WHERE r.mail_id = l.id AND r.type IN ('start', 'result')), l.created_at) AS at
      FROM letter AS l
      JOIN mail.vw_mail AS v ON v.id = l.id AND v.state IN ('rejected', 'uncertain')
)
SELECT 'mark'::character varying(10) AS type,
       m.key::character varying(20) AS key,
       m.at,
       m.amount,
       m.who,
       NULL::character varying(60) AS id,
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
       NULL::jsonb AS recent
  FROM (SELECT 'sent', d.at, 1::numeric, l.recipient FROM done AS d JOIN letter AS l ON l.id = d.id
        UNION ALL
        -- 等多久：從排進來到寄出幾秒；沒有寄的過程的不知道等多久，不算
        SELECT 'wait', d.at, round(extract(epoch FROM d.at - l.created_at)), l.recipient FROM done AS d JOIN letter AS l ON l.id = d.id WHERE d.attempt IS NOT NULL
        UNION ALL
        SELECT 'stuck', s.at, 1, l.recipient FROM stuck AS s JOIN letter AS l ON l.id = s.id
        UNION ALL
        SELECT 'turned', t.at, 1, l.recipient FROM turned AS t JOIN letter AS l ON l.id = t.id
        UNION ALL
        SELECT 'letters', d.at, 1, l.recipient FROM done AS d JOIN letter AS l ON l.id = d.id WHERE l.is_security) AS m(key, at, amount, who)
UNION ALL
SELECT 'event',
       e.key,
       e.at,
       NULL,
       e.who,
       e.key || '-' || l.id,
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
       (SELECT jsonb_agg(jsonb_build_array(to_char(p.at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'), p.text) ORDER BY p.at DESC, p.step DESC)
          FROM (SELECT l.created_at AS at, 0 AS step, '排進來' AS text
                UNION ALL
                (SELECT r.created_at, r.attempt,
                        '第 ' || r.attempt || ' 次，' || COALESCE(n.name, n.type, '已刪除的寄件服務') || '：' ||
                        CASE r.outcome WHEN 'sent' THEN '已寄出'
                             ELSE '被拒（' || COALESCE(NULLIF(concat_ws(' ', (r.status_code)::text, COALESCE(r.response ->> 'error', r.response ->> 'message', r.response #>> '{}')), ''), '沒有寫原因') || '）' END
                   FROM mail.mail AS r
                   LEFT JOIN sender.sender AS n ON n.id = r.sender_id
                  WHERE r.mail_id = l.id AND r.type = 'result'
                  ORDER BY r.attempt DESC LIMIT 5)) AS p)
  FROM letter AS l
  JOIN LATERAL (
        -- 寄出的安全信
        SELECT 'letters', 'security', l.created_at, CASE l.template_id WHEN 'account_login_warning' THEN 'serious' ELSE 'notice' END,
               COALESCE(l.said ->> 'name', l.recipient), l.title, CASE v.state WHEN 'sent' THEN '已寄安全信' WHEN 'rejected' THEN '安全信寄不出去' WHEN 'uncertain' THEN '安全信不確定寄出了沒' ELSE '安全信排著等寄' END,
               'manage-org-people', '寄給這個人的安全信', '封', l.recipient,
               jsonb_build_array(jsonb_build_array('裝置', COALESCE(l.said ->> 'device', '—')), jsonb_build_array('地點', COALESCE(l.said ->> 'place', '—')), jsonb_build_array('IP', COALESCE(l.said ->> 'ip', '—')))
          FROM mail.vw_mail AS v WHERE l.is_security AND v.id = l.id
        UNION ALL
        -- 寄不出去的
        SELECT 'stuck', 'mail', s.at, 'serious', l.title, s.state_text, CASE s.state WHEN 'rejected' THEN '還沒寄出，等重寄' ELSE '沒有收到結果，等確認要不要重寄' END,
               'manage-mail-letters', '寄不出去的信', '封', NULL, '[]'::jsonb
          FROM stuck AS s WHERE s.id = l.id
        UNION ALL
        -- 改用下一個寄件服務才寄出的
        SELECT 'turned', 'mail', t.at, 'notice', l.title, t.from_name || ' 寄不出去，改用 ' || t.to_name, '已寄出',
               'manage-watch.settings', '改用下一個寄件服務', '次', NULL, jsonb_build_array(jsonb_build_array(t.from_name || ' 回的原因', t.reason), jsonb_build_array('改用', t.to_name))
          FROM turned AS t WHERE t.id = l.id
       ) AS e(key, part, at, level, who, what, result, go_code, trend_name, trend_unit, trend_who, facts) ON true;

COMMENT ON VIEW mail.vw_mail_event IS '監控台要用的寄信紀錄，最近 60 天：mark 是發生一次的一個時間點，event 是要注意的一封信。event 庫的 event_log.vw_watch 連過來讀。';
COMMENT ON COLUMN mail.vw_mail_event.type IS 'mark＝發生一次；event＝要注意的一封信。';
COMMENT ON COLUMN mail.vw_mail_event.key IS '哪一件事：sent＝寄出；wait＝等了幾秒才寄出；stuck＝寄不出去；turned＝改用下一個寄件服務；letters＝寄出安全信。';
COMMENT ON COLUMN mail.vw_mail_event.at IS '什麼時候。';
COMMENT ON COLUMN mail.vw_mail_event.amount IS '[mark] 算多少：wait 是秒數，其他是 1。';
COMMENT ON COLUMN mail.vw_mail_event.who IS '[mark] 收件人；[event] 清單上寫的名稱：安全信是人名，其他是信的主旨。';
COMMENT ON COLUMN mail.vw_mail_event.id IS '[event] 這一筆的編號。';
COMMENT ON COLUMN mail.vw_mail_event.part IS '[event] 屬於哪一種功能：security＝資安；mail＝寄信。';
COMMENT ON COLUMN mail.vw_mail_event.level IS '[event] serious＝嚴重；notice＝注意。';
COMMENT ON COLUMN mail.vw_mail_event.what IS '[event] 發生什麼事。';
COMMENT ON COLUMN mail.vw_mail_event.result IS '[event] 處理結果。';
COMMENT ON COLUMN mail.vw_mail_event.go_code IS '[event] 能處理它的那一頁在目錄上的代碼；在監控台的設定處理的是「設定」那顆按鈕的代碼。';
COMMENT ON COLUMN mail.vw_mail_event.trend_name IS '[event] 它的走勢叫什麼。';
COMMENT ON COLUMN mail.vw_mail_event.trend_unit IS '[event] 走勢的單位。';
COMMENT ON COLUMN mail.vw_mail_event.trend_key IS '[event] 走勢算哪一種 mark。';
COMMENT ON COLUMN mail.vw_mail_event.trend_who IS '[event] 走勢只算這個收件人的；空的是每個人都算。';
COMMENT ON COLUMN mail.vw_mail_event.facts IS '[event] 現況，一項一組：名稱、值。';
COMMENT ON COLUMN mail.vw_mail_event.recent IS '[event] 最近的事件，新的在上面，一件一組：時間、做了什麼。';

GRANT SELECT ON mail.vw_mail_event TO kunigo;
