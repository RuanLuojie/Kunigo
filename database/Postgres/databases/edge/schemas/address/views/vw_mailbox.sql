-- 註冊用信箱的畫面要的每一列，以 type 區分
--   mailbox  現在有的每一個註冊用信箱：開了、沒刪、使用人還是辦好的；state 是 Cloudflare 那邊做到哪
--   removed  剛刪掉、還能復原的註冊用信箱（刪掉 10 秒內）；id 是刪除那一列，把那一列刪掉就是復原
--   person   能拿註冊用信箱的人：每一個辦好、有本人信箱的人員（「使用人」的選項）
CREATE VIEW address.vw_mailbox WITH (security_invoker = true) AS
WITH box AS (
    -- 開過的每一個註冊用信箱，和它之後第一筆刪除
    SELECT m.id, m.domain, m.local_part, m.note, m.employee_no, m.actor_no, m.created_at, m.updated_at, r.id AS removed_id, r.created_at AS removed_at
      FROM address.address AS m
      LEFT JOIN LATERAL (SELECT d.id, d.created_at
                           FROM address.address AS d
                          WHERE (d.type)::text = 'mailbox_delete' AND (d.domain)::text = (m.domain)::text AND (d.local_part)::text = (m.local_part)::text AND d.created_at >= m.created_at
                          ORDER BY d.created_at, d.id
                          LIMIT 1) AS r ON true
     WHERE (m.type)::text = 'mailbox'
), owner AS (
    SELECT o.employee_no, o.name, o.email, o.forward_to, o.ready_at
      FROM principal.vw_principal AS o
     WHERE (o.type)::text = 'user' AND o.state = 'ready' AND o.forward_to IS NOT NULL
), live AS (
SELECT b.id, b.domain, b.local_part, b.note, o.employee_no, o.name, b.actor_no, b.created_at, b.updated_at,
       -- Cloudflare 那邊做到哪：這個信箱現在是建成功、開著、轉到使用人的規則就是收信中；不是的話，開了之後最新送的那一筆被拒就是沒收下
       (CASE WHEN c.live THEN 'live' WHEN l.refused THEN 'refused' ELSE 'new' END) AS state,
       (CASE WHEN c.live OR l.refused IS NOT TRUE THEN NULL
             WHEN l.status_code = 404 AND jsonb_typeof(l.response -> 'result') = 'array' THEN 'Cloudflare 上找不到這個網域'
             ELSE COALESCE(l.response -> 'errors' -> 0 ->> 'message', 'HTTP ' || l.status_code) END) AS reason
  FROM box AS b
  JOIN owner AS o ON (o.employee_no)::text = (b.employee_no)::text
  -- 這個信箱在 Cloudflare 上現在的樣子：成功或還沒回覆的最新一筆（跟 vw_address 的算法一樣）
  LEFT JOIN LATERAL (SELECT ((a.type)::text = 'rule' AND a.enabled AND a.status_code BETWEEN 200 AND 299 AND (a.forward_to)::text = (o.forward_to)::text) AS live
                       FROM address.address AS a
                      WHERE (a.type)::text IN ('rule', 'rule_delete') AND (a.domain)::text = (b.domain)::text AND (a.local_part)::text = (b.local_part)::text
                        AND (a.status_code BETWEEN 200 AND 299 OR ((a.type)::text = 'rule_delete' AND a.status_code = 404)) IS NOT FALSE
                      ORDER BY a.created_at DESC, a.id
                      LIMIT 1) AS c ON true
  -- 開了之後最新送的那一筆轉寄規則
  LEFT JOIN LATERAL (SELECT a.status_code, a.response, (a.status_code NOT BETWEEN 200 AND 299) AS refused
                       FROM address.address AS a
                      WHERE (a.type)::text = 'rule' AND (a.domain)::text = (b.domain)::text AND (a.local_part)::text = (b.local_part)::text AND a.created_at >= b.created_at
                      ORDER BY a.created_at DESC, a.id
                      LIMIT 1) AS l ON true
 WHERE b.removed_id IS NULL
)
SELECT 'mailbox'::character varying(20) AS type, v.id, v.id AS box_id,
       ((v.local_part)::text || '@' || (v.domain)::text)::character varying(320) AS email,
       v.domain, v.local_part,
       (split_part((v.domain)::text, '.', 1))::character varying(63) AS sub,
       (substr((v.domain)::text, strpos((v.domain)::text, '.') + 1))::character varying(253) AS zone,
       v.note, v.employee_no, v.name,
       (v.state)::character varying(20) AS state,
       (CASE v.state WHEN 'live' THEN '收信中' WHEN 'refused' THEN 'Cloudflare 未接受' ELSE '建立中' END)::character varying(20) AS state_name,
       (CASE v.state WHEN 'live' THEN '收信中' WHEN 'refused' THEN 'Cloudflare 未接受：' || v.reason ELSE '建立中' END)::character varying(600) AS state_text,
       (v.reason)::character varying(500) AS reason,
       v.actor_no,
       (SELECT a.name FROM principal.vw_principal AS a WHERE (a.type)::text = 'user' AND (a.employee_no)::text = (v.actor_no)::text LIMIT 1) AS actor_name,
       v.created_at,
       to_char(v.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') AS created_text,
       to_char(v.updated_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') AS updated_text
  FROM live AS v
UNION ALL
SELECT 'removed', b.removed_id, b.id, ((b.local_part)::text || '@' || (b.domain)::text), b.domain, b.local_part, NULL, NULL, b.note, b.employee_no, NULL, NULL, NULL, NULL, NULL, NULL, NULL, b.removed_at, NULL, NULL
  FROM box AS b
 WHERE b.removed_at > now() - interval '10 seconds'
UNION ALL
SELECT 'person', NULL, NULL, o.email, NULL, NULL, NULL, NULL, NULL, o.employee_no, o.name, NULL, NULL, NULL, NULL, NULL, NULL, o.ready_at, NULL, NULL
  FROM owner AS o;

COMMENT ON VIEW address.vw_mailbox IS '註冊用信箱的畫面要的每一列：現在有的註冊用信箱和 Cloudflare 那邊做到哪（mailbox）、剛刪掉還能復原的（removed）、能拿註冊用信箱的人（person）。';
COMMENT ON COLUMN address.vw_mailbox.type IS 'mailbox＝現在有的註冊用信箱；removed＝刪掉 10 秒內、還能復原的註冊用信箱；person＝能拿註冊用信箱的人（辦好、有本人信箱的人員）。';
COMMENT ON COLUMN address.vw_mailbox.id IS '[mailbox] 開這個註冊用信箱的那一列；[removed] 刪除的那一列，把它刪掉就是復原；[person] 空的。';
COMMENT ON COLUMN address.vw_mailbox.box_id IS '[mailbox][removed] 開這個註冊用信箱的那一列；[person] 空的。';
COMMENT ON COLUMN address.vw_mailbox.email IS '[mailbox][removed] 這個註冊用信箱；[person] 他的公司信箱。';
COMMENT ON COLUMN address.vw_mailbox.domain IS '[mailbox][removed] 註冊用信箱的網域：子網域加主網域。';
COMMENT ON COLUMN address.vw_mailbox.local_part IS '[mailbox][removed] 信箱名稱：@ 前面那一段。';
COMMENT ON COLUMN address.vw_mailbox.sub IS '[mailbox] 子網域：網域的第一段。';
COMMENT ON COLUMN address.vw_mailbox.zone IS '[mailbox] 網域：子網域後面那一段。';
COMMENT ON COLUMN address.vw_mailbox.note IS '[mailbox][removed] 用途。';
COMMENT ON COLUMN address.vw_mailbox.employee_no IS '[mailbox][removed] 使用人：人員的 AD；[person] 這個人的 AD。';
COMMENT ON COLUMN address.vw_mailbox.name IS '[mailbox] 使用人的姓名；[person] 這個人的姓名。';
COMMENT ON COLUMN address.vw_mailbox.state IS '[mailbox] new＝建立中（還沒交給 Cloudflare，或 Cloudflare 還沒回）；live＝收信中；refused＝Cloudflare 沒收下。';
COMMENT ON COLUMN address.vw_mailbox.state_name IS '[mailbox] 狀態，畫面上顯示的字：建立中、收信中、Cloudflare 未接受。';
COMMENT ON COLUMN address.vw_mailbox.state_text IS '[mailbox] 狀態；Cloudflare 未接受時後面接它回的原因。';
COMMENT ON COLUMN address.vw_mailbox.reason IS '[mailbox] Cloudflare 沒收下時它回的原因；其餘是空的。';
COMMENT ON COLUMN address.vw_mailbox.actor_no IS '[mailbox] 最後修改的人：人員的 AD。';
COMMENT ON COLUMN address.vw_mailbox.actor_name IS '[mailbox] 最後修改的人的姓名。';
COMMENT ON COLUMN address.vw_mailbox.created_at IS '[mailbox] 開的時刻；[removed] 刪掉的時刻；[person] 辦好的時刻。';
COMMENT ON COLUMN address.vw_mailbox.created_text IS '[mailbox] 建立時間，台北時間，2026-12-14 14:30 的格式。';
COMMENT ON COLUMN address.vw_mailbox.updated_text IS '[mailbox] 最後修改時間，台北時間，2026-12-14 14:30 的格式。';

GRANT SELECT ON address.vw_mailbox TO kunigo;
