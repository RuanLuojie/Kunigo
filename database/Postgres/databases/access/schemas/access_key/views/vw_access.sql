-- 登入主題的 view：人員、裝置金鑰、登入、站台寫入的登入（票）、登出所有裝置、Claude 連線、通行金鑰、加入碼，以 type 區分。
-- 用途：每個請求依公鑰認人；n8n 照登入列與裝置金鑰決定下一張畫面；我的裝置清單；
-- 站台寫入的登入（ticket）：密碼驗完之後走到哪一步、是不是新裝置、票現在算不算數；寄不寄安全信由 event 庫的偵測規則決定。
CREATE VIEW access_key.vw_access WITH (security_invoker = true) AS
 WITH person AS (
         SELECT u.id AS account_id, u.employee_no, u.email, u.name, u.password_changed_at, u.password_hash, u.english_name
           FROM principal.principal u
          WHERE ((u.type)::text = 'user'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(u.employee_no)::text])))
        ), revoked AS (
         -- 撤銷過的每一列（登出、裝置、Claude 連線、通行金鑰）
         SELECT DISTINCT r.target_code AS code
           FROM access_key.access_key r
          WHERE (r.type)::text = 'revoke'::text
        ), device AS (
         -- 沒撤銷的裝置金鑰；核准的那一列與最新一筆通過的登入
         SELECT d.id, d.owner_no, d.code, d.public_key, d.match_number, d.revoke_token, d.created_at,
            a.approved_by, a.created_at AS approved_at,
            (a.id IS NOT NULL) AS approved,
            ( SELECT s.code FROM access_key.access_key s
                  WHERE (s.type)::text = 'login'::text AND (s.device_code)::text = (d.code)::text AND s.revoked_by IS NULL
                  ORDER BY s.id DESC LIMIT 1) AS session_code
           FROM access_key.access_key d
             LEFT JOIN LATERAL ( SELECT x.id, x.approved_by, x.created_at FROM access_key.access_key x
                  WHERE (x.type)::text = 'approve'::text AND (x.device_code)::text = (d.code)::text
                  ORDER BY x.id LIMIT 1) a ON true
          WHERE (d.type)::text = 'device'::text AND NOT EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (d.code)::text)
            -- 本人按過登出所有裝置，在那之前的裝置金鑰都不算數
            AND NOT EXISTS ( SELECT 1 FROM access_key.access_key o WHERE (o.type)::text = 'logout_all'::text AND (o.owner_no)::text = (d.owner_no)::text AND o.created_at > d.created_at)
        ), seen AS (
         SELECT g.device, g.ua_brands, g.platform, g.model, g.user_agent, g.ip_address, g.country, g.city, g.region, g.created_at,
            row_number() OVER (PARTITION BY g.device ORDER BY g.created_at DESC) AS sort
           FROM event_log.event_log g
          WHERE (g.type)::text = ANY (ARRAY['login'::text, 'device_request'::text, 'join_request'::text, 'login_failed'::text, 'mcp_grant'::text, 'logout_all'::text])
        ), place AS (
         SELECT s.device,
            access_key.device_name(s.ua_brands, s.platform, s.model, (s.user_agent)::text) AS title,
            COALESCE(NULLIF(concat_ws(', '::text, s.city, s.region, (s.country)::text), ''::text), '—'::text) AS place,
            COALESCE(host(s.ip_address), '—'::text) AS ip,
            s.created_at
           FROM seen s
          WHERE s.sort = 1
        ), login AS (
         SELECT l.*,
            -- 至此筆為止，15 分鐘內、上次通過後，未核准裝置的密碼錯誤次數
            ( SELECT count(*) FROM access_key.access_key f
                  WHERE (f.type)::text = 'login'::text AND (f.owner_no)::text = (l.owner_no)::text AND (f.revoked_by)::text = 'wrong'::text
                    AND f.created_at > l.created_at - '00:15:00'::interval AND f.id <= l.id
                    AND f.created_at > COALESCE(( SELECT max(s.created_at) FROM access_key.access_key s
                           WHERE (s.type)::text = 'login'::text AND (s.owner_no)::text = (l.owner_no)::text AND s.id < l.id
                             AND s.revoked_by IS NULL), '-infinity'::timestamp with time zone)
                    AND NOT EXISTS ( SELECT 1 FROM access_key.access_key a
                           WHERE (a.type)::text = 'approve'::text AND (a.device_code)::text = (f.device_code)::text AND a.created_at < f.created_at)) AS strangers,
            EXISTS ( SELECT 1 FROM access_key.access_key a
                  WHERE (a.type)::text = 'approve'::text AND (a.device_code)::text = (l.device_code)::text AND a.created_at <= l.created_at) AS known
           FROM access_key.access_key l
          WHERE (l.type)::text = 'login'::text AND l.ip_address IS NULL
        ), tk AS (
         -- 站台寫入的登入（帶 IP）：裝置名稱照瀏覽器送來的裝置資訊算
         SELECT l.id, l.owner_no, l.code, l.email, l.leaked, l.match_number, l.revoked_by, l.revoke_token, l.secret_hash, l.ip_address, l.created_at,
            -- 網段：IPv6 取前 64 位（同一條網路線一樣、位址每天換也一樣），IPv4 是整個位址
            network(set_masklen(l.ip_address, CASE family(l.ip_address) WHEN 6 THEN 64 ELSE 32 END)) AS network,
            access_key.device_name(l.ua_brands, l.platform, l.model, (l.user_agent)::text) AS title
           FROM access_key.access_key l
          WHERE (l.type)::text = 'login'::text AND l.ip_address IS NOT NULL
        ), approval AS (
         -- 核准站台寫入的登入；算數的是：同一人的另一筆登入選對數字，或用了這個人沒用過、沒過期的加入碼或設定連結
         SELECT a.id, a.target_code, a.approved_by, a.answer_number, a.created_at,
            ((a.answer_number = t.match_number AND EXISTS ( SELECT 1 FROM tk x WHERE (x.code)::text = (a.approved_by)::text AND (x.owner_no)::text = (t.owner_no)::text))
             OR EXISTS ( SELECT 1 FROM access_key.access_key j
                  WHERE (j.type)::text = ANY (ARRAY['join_code'::text, 'setup'::text]) AND (j.code)::text = (a.approved_by)::text AND (j.owner_no)::text = (t.owner_no)::text
                    AND COALESCE(j.expires_at, 'infinity'::timestamp with time zone) > a.created_at
                    AND NOT EXISTS ( SELECT 1 FROM access_key.access_key u WHERE (u.type)::text = 'approve'::text AND (u.approved_by)::text = (j.code)::text AND u.id < a.id))) AS counts
           FROM access_key.access_key a
             JOIN tk t ON (t.code)::text = (a.target_code)::text
          WHERE (a.type)::text = 'approve'::text
        ), ticket AS (
         -- 每一筆站台寫入的登入：核准過、選錯數字（加入碼不對不算，可以再輸入）、同一個網段加同一個裝置名稱之前核准過（known）
         SELECT t.*,
            EXISTS ( SELECT 1 FROM approval a WHERE (a.target_code)::text = (t.code)::text AND a.counts) AS approved,
            EXISTS ( SELECT 1 FROM approval a WHERE (a.target_code)::text = (t.code)::text AND NOT a.counts AND a.answer_number IS NOT NULL) AS mismatch,
            EXISTS ( SELECT 1 FROM approval a JOIN tk k ON (k.code)::text = (a.target_code)::text
                  WHERE a.counts AND (k.owner_no)::text = (t.owner_no)::text AND k.network = t.network AND k.title = t.title AND a.created_at < t.created_at) AS known
           FROM tk t
        )
 -- 人員：新增通行金鑰時的排除清單
 SELECT 'account'::character varying(20) AS type,
    p.account_id, p.employee_no, p.email, p.name,
    NULL::character varying(64) AS code,
    NULL::character varying(64) AS device_code,
    ARRAY( SELECT k.credential_id FROM access_key.access_key k
            WHERE (k.type)::text = 'passkey'::text AND (k.owner_no)::text = (p.employee_no)::text AND NOT EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (k.code)::text)) AS credential_ids,
    NULL::bytea AS public_key, NULL::text AS credential_id, NULL::bytea AS user_handle, NULL::bigint AS sign_count, NULL::text[] AS transports,
    NULL::character varying(20) AS step, NULL::character varying(20) AS answer,
    -- 現在還能試幾次：15 分鐘內、上次通過後，未核准裝置的密碼錯誤次數，滿 5 次就鎖住
    (5 - ( SELECT count(*) FROM access_key.access_key f
            WHERE (f.type)::text = 'login'::text AND (f.owner_no)::text = (p.employee_no)::text AND (f.revoked_by)::text = 'wrong'::text
              AND f.created_at > now() - '00:15:00'::interval
              AND f.created_at > COALESCE(( SELECT max(s.created_at) FROM access_key.access_key s
                     WHERE (s.type)::text = 'login'::text AND (s.owner_no)::text = (p.employee_no)::text AND s.revoked_by IS NULL), '-infinity'::timestamp with time zone)
              AND NOT EXISTS ( SELECT 1 FROM access_key.access_key a
                     WHERE (a.type)::text = 'approve'::text AND (a.device_code)::text = (f.device_code)::text AND a.created_at < f.created_at)))::integer AS remaining,
    NULL::integer AS leaked,
    NULL::smallint AS match_number, NULL::smallint[] AS options,
    NULL::boolean AS active, NULL::character varying(64) AS session_code,
    NULL::text AS title, NULL::text AS place, NULL::text AS ip, NULL::timestamp with time zone AS first_at, NULL::timestamp with time zone AS last_at,
    NULL::bytea AS secret_hash, NULL::bytea AS refresh_hash, NULL::character varying(64) AS approved_by,
    NULL::timestamp with time zone AS expires_at, NULL::timestamp with time zone AS refresh_expires_at, NULL::interval AS lasts,
    NULL::integer AS id,
    NULL::character varying(64) AS notice_token,
    NULL::character varying(20) AS audit_type,
    p.password_hash,
    (p.english_name IS NOT NULL) AS enrolled,
    (p.password_hash IS NOT NULL) AS welcomed,
    NULL::cidr AS network
   FROM person p
UNION ALL
 -- 裝置金鑰：登入是否有效（已核准、未登出、未閒置超過 lasts、不早於密碼變更）；待核准者附三個選項數字
 SELECT (t.kind)::character varying(20),
    p.account_id, p.employee_no, p.email, p.name,
    d.code, d.code,
    NULL,
    d.public_key, NULL, NULL, NULL, NULL,
    (t.step)::character varying(20), NULL, NULL, NULL,
    d.match_number,
    ARRAY( SELECT o.n FROM (VALUES (d.match_number), ((((d.match_number - 10 + 17 + d.id % 7) % 90) + 10)::smallint), ((((d.match_number - 10 + 53 + d.id % 11) % 90) + 10)::smallint)) o(n)
            ORDER BY md5(o.n::text || d.code)),
    ( d.approved AND s.id IS NOT NULL AND NOT EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (s.code)::text) AND s.created_at >= COALESCE(date_trunc('second'::text, p.password_changed_at), '-infinity'::timestamp with time zone)
      AND GREATEST(s.created_at, ( SELECT max(x.created_at) FROM access_key.access_key x
                                   WHERE (x.type)::text = 'use'::text AND (x.device_code)::text = (d.code)::text AND x.created_at >= s.created_at)) > now() - s.lasts),
    d.session_code,
    w.title, w.place, w.ip, COALESCE(d.approved_at, d.created_at),
    ( SELECT max(x.created_at) FROM access_key.access_key x WHERE (x.type)::text = 'use'::text AND (x.device_code)::text = (d.code)::text),
    NULL, NULL, d.approved_by,
    NULL, NULL, s.lasts,
    d.id,
    d.revoke_token,
    (t.audit)::character varying(20),
    NULL::text,
    NULL::boolean, NULL::boolean, NULL::cidr
   FROM device d
     JOIN ( VALUES (true, 'device'::text, 'done'::text, 'login'::text), (false, 'pending'::text, 'pending'::text, NULL::text)) t(approved, kind, step, audit) ON t.approved = d.approved
     JOIN person p ON (p.employee_no)::text = (d.owner_no)::text
     LEFT JOIN access_key.access_key s ON (s.type)::text = 'login'::text AND (s.code)::text = (d.session_code)::text
     LEFT JOIN place w ON (w.device)::text = (d.code)::text
UNION ALL
 -- 登入：步驟（done 放行、pending 待核准、join 輸入加入碼、login 未通過）與回覆種類
 SELECT 'login'::character varying(20),
    p.account_id, l.owner_no, COALESCE(p.email, l.email), p.name,
    l.code, l.device_code,
    NULL,
    l.public_key, l.credential_id, NULL, l.sign_count, NULL,
    ( SELECT (x.step)::character varying(20)
        FROM ( VALUES (1, 'login'::text, l.revoked_by IS NOT NULL),
                      (2, 'done'::text, COALESCE(v.approved, false)),
                      (3, 'join'::text, NOT EXISTS ( SELECT 1 FROM device a WHERE (a.owner_no)::text = (l.owner_no)::text AND a.approved)),
                      (4, 'pending'::text, true)) x(sort, step, holds)
       WHERE x.holds ORDER BY x.sort LIMIT 1),
    ( SELECT (x.answer)::character varying(20)
        FROM ( VALUES (1, 'wrong_known'::text, (l.revoked_by)::text = 'wrong'::text AND l.known),
                      (2, 'locked'::text, (l.revoked_by)::text = 'wrong'::text AND l.strangers >= 5),
                      (3, (l.revoked_by)::text, l.revoked_by IS NOT NULL),
                      (4, 'passed'::text, true)) x(sort, answer, holds)
       WHERE x.holds ORDER BY x.sort LIMIT 1),
    (5 - l.strangers)::integer, l.leaked,
    v.match_number, NULL,
    NULL, NULL,
    w.title, w.place, w.ip, l.created_at, l.created_at,
    NULL, NULL, v.approved_by,
    NULL, NULL, l.lasts,
    l.id,
    l.revoke_token,
    ( SELECT (x.event)::character varying(20)
        FROM ( VALUES ('passed'::text, true, 'login'::text), ('passed'::text, false, 'device_request'::text),
                      ('leaked'::text, NULL::boolean, 'login_leaked'::text), ('locked'::text, NULL::boolean, 'login_failed'::text),
                      ('wrong'::text, NULL::boolean, 'login_failed'::text), ('passkey'::text, NULL::boolean, 'login_failed'::text)) x(answer, approved, event)
       WHERE x.answer = COALESCE((l.revoked_by)::text, 'passed'::text) AND (x.approved IS NULL OR x.approved = COALESCE(v.approved, false))),
    NULL::text,
    NULL::boolean, NULL::boolean, NULL::cidr
   FROM login l
     LEFT JOIN person p ON (p.employee_no)::text = (l.owner_no)::text
     LEFT JOIN device v ON (v.code)::text = (l.device_code)::text
     LEFT JOIN place w ON (w.device)::text = (l.device_code)::text
UNION ALL
 -- 登出所有裝置：依權杖找到的人員
 SELECT 'logout_all'::character varying(20),
    p.account_id, p.employee_no, p.email, p.name,
    k.code, NULL,
    NULL,
    NULL, NULL, NULL, NULL, NULL,
    'done'::character varying(20), 'passed'::character varying(20), NULL, NULL,
    NULL, NULL,
    NULL, NULL,
    w.title, w.place, w.ip, k.created_at, k.created_at,
    NULL, NULL, NULL,
    NULL, NULL, NULL,
    k.id,
    k.revoke_token,
    'logout_all'::character varying(20),
    NULL::text,
    NULL::boolean, NULL::boolean, NULL::cidr
   FROM access_key.access_key k
     JOIN person p ON (p.employee_no)::text = (k.owner_no)::text
     LEFT JOIN place w ON (w.device)::text = (k.code)::text
  WHERE (k.type)::text = 'logout_all'::text
UNION ALL
 -- Claude 連線：權杖仍有效者
 SELECT 'connection'::character varying(20),
    p.account_id, p.employee_no, p.email, p.name,
    c.code, c.approved_by,
    NULL,
    NULL, NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL,
    NULL, NULL,
    (COALESCE(n.expires_at, c.expires_at) > now()), NULL,
    w.title, w.place, w.ip, c.created_at, w.created_at,
    COALESCE(n.secret_hash, c.secret_hash), COALESCE(n.refresh_hash, c.refresh_hash), c.approved_by,
    COALESCE(n.expires_at, c.expires_at), COALESCE(n.refresh_expires_at, c.refresh_expires_at), COALESCE(n.lasts, c.lasts),
    c.id,
    NULL,
    NULL,
    NULL::text,
    NULL::boolean, NULL::boolean, NULL::cidr
   FROM access_key.access_key c
     JOIN person p ON (p.employee_no)::text = (c.owner_no)::text
     LEFT JOIN place w ON (w.device)::text = (c.code)::text
     LEFT JOIN LATERAL ( SELECT x.secret_hash, x.refresh_hash, x.expires_at, x.refresh_expires_at, x.lasts FROM access_key.access_key x
          WHERE (x.type)::text = 'renew'::text AND (x.target_code)::text = (c.code)::text
          ORDER BY x.id DESC LIMIT 1) n ON true
  WHERE (c.type)::text = 'connection'::text AND NOT EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (c.code)::text)
    AND COALESCE(GREATEST(COALESCE(n.expires_at, c.expires_at), COALESCE(n.refresh_expires_at, c.refresh_expires_at)), 'infinity'::timestamp with time zone) > now()
UNION ALL
 -- 通行金鑰：目前簽章次數取建立時與各次登入驗證值的最大者
 SELECT 'passkey'::character varying(20),
    p.account_id, p.employee_no, p.email, p.name,
    k.code, NULL,
    NULL,
    k.public_key, k.credential_id, k.user_handle,
    GREATEST(k.sign_count, ( SELECT max(l.sign_count) FROM access_key.access_key l WHERE (l.type)::text = 'login'::text AND l.credential_id = k.credential_id AND l.revoked_by IS NULL)),
    k.transports,
    NULL, NULL, NULL, NULL,
    NULL, NULL,
    NULL, NULL,
    k.name, NULL, NULL, k.created_at,
    ( SELECT max(l.created_at) FROM access_key.access_key l WHERE (l.type)::text = 'login'::text AND l.credential_id = k.credential_id AND l.revoked_by IS NULL),
    NULL, NULL, NULL,
    NULL, NULL, NULL,
    k.id,
    NULL,
    NULL,
    NULL::text,
    NULL::boolean, NULL::boolean, NULL::cidr
   FROM access_key.access_key k
     JOIN person p ON (p.employee_no)::text = (k.owner_no)::text
  WHERE (k.type)::text = 'passkey'::text AND NOT EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (k.code)::text)
UNION ALL
 -- 加入碼、設定連結：還沒用過、沒過期才有效（用過＝有一筆 approve 的核准者是它）；設定連結另外要是這個人最新的一條（重發過的舊連結不能用）；人員停用、刪除了就沒有這一列
 SELECT j.type,
    p.account_id, p.employee_no, p.email, p.name,
    j.code, NULL,
    NULL,
    NULL, NULL, NULL, NULL, NULL,
    NULL, NULL, NULL, NULL,
    NULL, NULL,
    (NOT EXISTS ( SELECT 1 FROM access_key.access_key a WHERE (a.type)::text = 'approve'::text AND (a.approved_by)::text = (j.code)::text)
      AND COALESCE(j.expires_at, 'infinity'::timestamp with time zone) > now()
      AND NOT ((j.type)::text = 'setup'::text AND EXISTS ( SELECT 1 FROM access_key.access_key n WHERE (n.type)::text = 'setup'::text AND (n.owner_no)::text = (j.owner_no)::text AND n.id > j.id))), NULL,
    NULL, NULL, NULL, j.created_at, NULL,
    NULL, NULL, NULL,
    j.expires_at, NULL, NULL,
    j.id,
    NULL,
    NULL,
    NULL::text,
    NULL::boolean, NULL::boolean, NULL::cidr
   FROM access_key.access_key j
     JOIN person p ON (p.employee_no)::text = (j.owner_no)::text
  WHERE (j.type)::text = ANY (ARRAY['join_code'::text, 'setup'::text])
UNION ALL
 -- 站台寫入的登入（票）：步驟（done 放行、pending 待核准、join 輸入加入碼、login 未通過）、回覆種類、票算不算數
 SELECT 'ticket'::character varying(20),
    p.account_id, t.owner_no, COALESCE(p.email, t.email), p.name,
    t.code, NULL,
    NULL,
    NULL, NULL, NULL, NULL, NULL,
    (s.step)::character varying(20), (r.answer)::character varying(20),
    (5 - c.strangers - ((COALESCE((t.revoked_by)::text, ''::text) = 'wrong'::text AND NOT t.known))::integer)::integer, t.leaked,
    t.match_number,
    ARRAY( SELECT o.n FROM (VALUES (t.match_number), ((((t.match_number - 10 + 17 + t.id % 7) % 90) + 10)::smallint), ((((t.match_number - 10 + 53 + t.id % 11) % 90) + 10)::smallint)) o(n)
            ORDER BY md5(o.n::text || (t.code)::text)),
    (s.step = 'done'::text AND p.account_id IS NOT NULL
      AND NOT EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (t.code)::text)
      AND NOT EXISTS ( SELECT 1 FROM access_key.access_key g WHERE (g.type)::text = 'logout_all'::text AND (g.owner_no)::text = (t.owner_no)::text AND g.created_at > t.created_at)
      AND t.created_at >= COALESCE(date_trunc('second'::text, p.password_changed_at), '-infinity'::timestamp with time zone)),
    NULL,
    t.title, '—'::text, host(t.ip_address), t.created_at, t.created_at,
    t.secret_hash, NULL, ( SELECT a.approved_by FROM approval a WHERE (a.target_code)::text = (t.code)::text AND a.counts ORDER BY a.id LIMIT 1),
    NULL, NULL, NULL,
    t.id,
    t.revoke_token,
    ( SELECT (x.event)::character varying(20)
        FROM ( VALUES ('passed'::text, 'done'::text, 'login'::text), ('passed'::text, 'pending'::text, 'device_request'::text), ('passed'::text, 'join'::text, 'join_request'::text),
                      ('leaked'::text, NULL::text, 'login_leaked'::text), ('locked'::text, NULL::text, 'login_failed'::text), ('wrong'::text, NULL::text, 'login_failed'::text),
                      ('wrong_known'::text, NULL::text, 'login_failed'::text),
                      ('blocked'::text, NULL::text, 'login_blocked'::text)) x(answer, step, event)
       WHERE x.answer = r.answer AND (x.step IS NULL OR x.step = s.step)),
    NULL::text,
    NULL::boolean, NULL::boolean, t.network
   FROM ticket t
     LEFT JOIN person p ON (p.employee_no)::text = (t.owner_no)::text
     -- 這一筆之前：15 分鐘內、上次放行之後，沒核准過的網段加裝置名稱打錯密碼的次數
     CROSS JOIN LATERAL ( SELECT (count(*))::integer AS strangers FROM ticket f
          WHERE (f.owner_no)::text = (t.owner_no)::text AND (f.revoked_by)::text = 'wrong'::text AND NOT f.known AND f.id < t.id
            AND f.created_at > t.created_at - '00:15:00'::interval
            AND f.created_at > COALESCE(( SELECT max(e.created_at) FROM ticket e
                   WHERE (e.owner_no)::text = (t.owner_no)::text AND e.id < t.id AND e.revoked_by IS NULL AND (e.known OR e.approved)), '-infinity'::timestamp with time zone)) c
     CROSS JOIN LATERAL ( SELECT x.answer
        FROM ( VALUES (1, 'wrong_known'::text, (t.revoked_by)::text = 'wrong'::text AND t.known),
                      (2, 'locked'::text, NOT t.known AND c.strangers >= 5),
                      (3, 'mismatch'::text, t.mismatch AND NOT t.approved),
                      (4, (t.revoked_by)::text, t.revoked_by IS NOT NULL),
                      (5, 'revoked'::text, EXISTS ( SELECT 1 FROM revoked v WHERE (v.code)::text = (t.code)::text)),
                      (6, 'passed'::text, true)) x(sort, answer, holds)
       WHERE x.holds ORDER BY x.sort LIMIT 1) r
     CROSS JOIN LATERAL ( SELECT x.step
        FROM ( VALUES (1, 'login'::text, r.answer <> 'passed'::text),
                      (2, 'done'::text, t.known OR t.approved),
                      (3, 'join'::text, NOT EXISTS ( SELECT 1 FROM approval a JOIN tk k ON (k.code)::text = (a.target_code)::text WHERE a.counts AND (k.owner_no)::text = (t.owner_no)::text)
                                        AND NOT EXISTS ( SELECT 1 FROM device d WHERE (d.owner_no)::text = (t.owner_no)::text AND d.approved)),
                      (4, 'pending'::text, true)) x(sort, step, holds)
       WHERE x.holds ORDER BY x.sort LIMIT 1) s;

COMMENT ON VIEW access_key.vw_access IS '登入主題：人員、裝置金鑰、登入、站台寫入的登入（票）、登出所有裝置、Claude 連線、通行金鑰、加入碼，以 type 區分；核准、撤銷、換權杖從 access_key 的事件列算。';

COMMENT ON COLUMN access_key.vw_access.type IS 'account＝人員；device＝已核准的裝置金鑰；pending＝待核准的裝置金鑰；login＝n8n 寫入的一次登入；ticket＝站台寫入的一次登入（票）；logout_all＝登出所有裝置；connection＝Claude 連線；passkey＝通行金鑰；join_code＝加入碼；setup＝設定連結。';
COMMENT ON COLUMN access_key.vw_access.account_id IS '帳號編號（principal.id）。';
COMMENT ON COLUMN access_key.vw_access.employee_no IS '人員 AD；查詢依此限定本人。';
COMMENT ON COLUMN access_key.vw_access.email IS '信箱；[login] 對不到人員時為輸入的信箱。';
COMMENT ON COLUMN access_key.vw_access.name IS '姓名。';
COMMENT ON COLUMN access_key.vw_access.code IS '編號（access_key.code）。';
COMMENT ON COLUMN access_key.vw_access.device_code IS '[device][pending][login] 裝置金鑰編號；[connection] 同意授權時的裝置金鑰。';
COMMENT ON COLUMN access_key.vw_access.credential_ids IS '[account] 有效通行金鑰的識別碼；新增通行金鑰時排除。';
COMMENT ON COLUMN access_key.vw_access.public_key IS '[device][pending] 裝置金鑰公鑰；[login] 登入時簽名的公鑰；[passkey] 通行金鑰公鑰。';
COMMENT ON COLUMN access_key.vw_access.credential_id IS '[passkey][login] 通行金鑰識別碼。';
COMMENT ON COLUMN access_key.vw_access.user_handle IS '[passkey] 使用者代碼。';
COMMENT ON COLUMN access_key.vw_access.sign_count IS '[passkey] 目前簽章次數；[login] 驗證通過時的簽章次數。';
COMMENT ON COLUMN access_key.vw_access.transports IS '[passkey] 驗證器傳輸方式。';
COMMENT ON COLUMN access_key.vw_access.step IS '[login][ticket] 步驟：done 放行、pending 待核准、join 輸入加入碼、login 未通過；[device] done；[pending] pending；[logout_all] done。';
COMMENT ON COLUMN access_key.vw_access.answer IS '[login][ticket] 回覆種類：passed 或拒絕原因（wrong、wrong_known、locked、leaked、passkey、no_key、blocked＝登入那一刻帳號、信箱或信箱的網域在黑名單上；[ticket] 另有 mismatch＝核准時選錯數字、revoked＝被登出、撤銷或拒絕）。';
COMMENT ON COLUMN access_key.vw_access.remaining IS '[account] 現在還能試幾次（15 分鐘內、上次通過後，未核准裝置的密碼錯誤，滿 5 次鎖住）；[login][ticket] 這一次之後剩幾次（[ticket] 以沒核准過的 IP 加裝置名稱算）。';
COMMENT ON COLUMN access_key.vw_access.leaked IS '[login][ticket] 密碼在外洩資料中出現的次數。';
COMMENT ON COLUMN access_key.vw_access.match_number IS '[pending][login][ticket] 核准時須選出的數字。';
COMMENT ON COLUMN access_key.vw_access.options IS '[pending][ticket] 核准時的三個選項數字（含正確者）。';
COMMENT ON COLUMN access_key.vw_access.active IS '[device] 登入有效：已核准、未登出、未閒置超過 lasts、不早於密碼變更；[ticket] 票算數：放行（done）、人員有效、沒登出、之後沒有登出所有裝置、不早於密碼變更；[connection] 通行權杖未過期；[join_code][setup] 還沒用過、沒過期。';
COMMENT ON COLUMN access_key.vw_access.session_code IS '[device][pending] 目前登入的編號（最新一筆通過的 login）。';
COMMENT ON COLUMN access_key.vw_access.title IS '裝置名稱（瀏覽器、作業系統、型號；[ticket] 照這一次登入送來的裝置資訊）；[passkey] 通行金鑰名稱；無資料為「—」。';
COMMENT ON COLUMN access_key.vw_access.place IS '地點（城市、區域、國家）；無資料為「—」。';
COMMENT ON COLUMN access_key.vw_access.ip IS 'IP 位址；[ticket] 這一次登入的 IP；無資料為「—」。';
COMMENT ON COLUMN access_key.vw_access.first_at IS '加入或建立的時刻。';
COMMENT ON COLUMN access_key.vw_access.last_at IS '最後使用的時刻。';
COMMENT ON COLUMN access_key.vw_access.secret_hash IS '[connection] 通行權杖的 SHA-256；[ticket] 票根的 SHA-256。';
COMMENT ON COLUMN access_key.vw_access.refresh_hash IS '[connection] 更新權杖的 SHA-256。';
COMMENT ON COLUMN access_key.vw_access.approved_by IS '[device][pending][login] 核准者；[ticket] 算數的核准者（另一筆登入的編號、加入碼的雜湊或設定連結的權杖）；空為待核准。';
COMMENT ON COLUMN access_key.vw_access.expires_at IS '[connection] 通行權杖到期時刻；[join_code] 加入碼到期時刻，空為不限；[setup] 設定連結到期時刻。';
COMMENT ON COLUMN access_key.vw_access.refresh_expires_at IS '[connection] 更新權杖到期時刻。';
COMMENT ON COLUMN access_key.vw_access.lasts IS '[device][login] 閒置多久後登入結束；[connection] 通行權杖效期長度。';
COMMENT ON COLUMN access_key.vw_access.id IS 'access_key 編號。';
COMMENT ON COLUMN access_key.vw_access.notice_token IS '安全信「不是我」連結的權杖；event 庫寄安全信時照事件的 device（票的編號）來拿。';
COMMENT ON COLUMN access_key.vw_access.audit_type IS '要記的登入事件種類（event_log.type）；不需記為空。';

COMMENT ON COLUMN access_key.vw_access.enrolled IS '[account] 申辦開的人員：申辦時填了英文全名，拿到公司信箱（也就是 email）。';
COMMENT ON COLUMN access_key.vw_access.welcomed IS '[account] 已經設了密碼；申辦開的人員設密碼和排歡迎信是同一筆寫入，所以也代表歡迎信已經排進寄信佇列。';

COMMENT ON COLUMN access_key.vw_access.password_hash IS '[account] 密碼的印鑑樣本：bcrypt；登入時由 access_key.password_matches 比對。';
COMMENT ON COLUMN access_key.vw_access.network IS '[ticket] 這一次登入的網段：IPv6 取前 64 位，IPv4 是整個位址；票只在這個網段算數，同一個網段加同一個裝置名稱核准過就認得這台裝置。';

GRANT SELECT ON access_key.vw_access TO kunigo;
