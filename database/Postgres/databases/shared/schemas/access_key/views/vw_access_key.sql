-- 登入狀態：讓站台知道每個人、每張票、每台裝置現在能不能進站，沒過的原因是什麼
CREATE VIEW access_key.vw_access_key WITH (security_invoker = true) AS
 WITH person AS NOT MATERIALIZED (
         SELECT u.account_id, (u.employee_no)::character varying(40) AS employee_no, (u.email)::character varying(255) AS email, (u.name)::character varying(100) AS name, u.password_changed_at
           FROM principal.people_in() u
        ), place AS (
         SELECT s.device,
            access_key.device_name(s.ua_brands, s.platform, s.model, (s.user_agent)::text) AS title,
            ip_range.place_name(s.city, s.region, s.country) AS place,
            COALESCE(host(s.ip_address), '—'::text) AS ip
           FROM event_log.logout_place() s
        ), tk AS NOT MATERIALIZED (
         SELECT l.id, l.owner_no, l.code, l.email, l.match_number, l.revoke_token, l.secret_hash, l.ip_address, l.created_at, l.used_at,
            ip_range.network_of(l.ip_address) AS network,
            access_key.device_name(l.ua_brands, l.platform, l.model, (l.user_agent)::text) AS title,
            ip_range.place_name(l.city, l.region, (l.country)::text) AS place
           FROM access_key.access_key l
          WHERE (l.type)::text = 'login'::text
        ), judged AS NOT MATERIALIZED (
         SELECT t.*, p.account_id, p.email AS owner_email, p.name, s.step AS first_step, s.answer, s.remaining, s.minutes,
            (t.used_at > access_key.idle_since() AND s.step = 'done'::text AND p.account_id IS NOT NULL
              AND NOT EXISTS ( SELECT 1 FROM access_key.access_key g WHERE (g.type)::text = 'logout_all'::text AND (g.owner_no)::text = (t.owner_no)::text AND g.created_at > t.created_at)
              AND t.created_at >= COALESCE(p.password_changed_at, '-infinity'::timestamp with time zone)) AS active
           FROM tk t
             LEFT JOIN person p ON (p.employee_no)::text = (t.owner_no)::text
             CROSS JOIN LATERAL access_key.judge_ticket(t.id) s
        ), ticket_row AS NOT MATERIALIZED (
         SELECT t.account_id, t.owner_no AS employee_no, COALESCE(t.owner_email, t.email) AS email, t.name,
            t.code,
            (CASE WHEN t.first_step = 'pending'::text AND NOT EXISTS ( SELECT 1 FROM judged o WHERE (o.owner_no)::text = (t.owner_no)::text AND o.used_at > access_key.idle_since() AND o.active) THEN 'join'::text
                  ELSE t.first_step END)::character varying(20) AS step,
            (t.answer)::character varying(20) AS answer,
            t.remaining,
            t.match_number,
            ARRAY( SELECT o.n FROM (VALUES (t.match_number), ((((t.match_number - 10 + 17 + t.id % 7) % 90) + 10)::smallint), ((((t.match_number - 10 + 53 + t.id % 11) % 90) + 10)::smallint)) o(n)
                    ORDER BY md5(o.n::text || (t.code)::text)) AS options,
            t.active,
            t.title, t.place, host(t.ip_address) AS ip, t.created_at AS first_at,
            to_char(t.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') AS first_text,
            t.secret_hash,
            NULL::timestamp with time zone AS expires_at,
            t.id,
            t.revoke_token AS notice_token,
            ( SELECT (x.event)::character varying(20)
                FROM ( VALUES ('passed'::text, 'done'::text, 'login'::text), ('passed'::text, 'pending'::text, 'device_request'::text), ('passed'::text, 'join'::text, 'join_request'::text),
                              ('locked'::text, NULL::text, 'login_failed'::text), ('wrong'::text, NULL::text, 'login_failed'::text),
                              ('wrong_known'::text, NULL::text, 'login_failed'::text),
                              ('blocked'::text, NULL::text, 'login_blocked'::text)) x(answer, step, event)
               WHERE x.answer = t.answer AND (x.step IS NULL OR x.step = t.first_step)) AS audit_type,
            t.network,
            ( SELECT x.note
                FROM ( VALUES ('wrong'::text, '信箱或密碼不正確' || COALESCE(format('，這台裝置還可以再試 %s 次', t.remaining), '')),
                              ('wrong_known'::text, '信箱或密碼不正確'::text),
                              ('locked'::text, '此帳號近期有多次登入失敗，' || COALESCE(t.minutes || ' 分鐘內', '') || '只接受登入過的裝置'),
                              ('mismatch'::text, '這次的核准已取消，請重新登入'::text),
                              ('blocked'::text, '這個帳號暫時不能登入，請稍後再試'::text)) x(answer, note)
               WHERE x.answer = t.answer) AS note,
            t.used_at
           FROM judged t
        ), me AS (
         SELECT decode(NULLIF(current_setting('app.ticket'::text, true), ''::text), 'hex'::text) AS hash,
            NULLIF(current_setting('app.ip'::text, true), ''::text) AS ip,
            (NULLIF(current_setting('app.account_id'::text, true), ''::text))::integer AS account_id
        )
 SELECT 'account'::character varying(20) AS type,
    p.account_id, p.employee_no, p.email, p.name,
    NULL::character varying(64) AS code,
    NULL::character varying(20) AS step, NULL::character varying(20) AS answer,
    NULL::integer AS remaining,
    NULL::smallint AS match_number, NULL::smallint[] AS options,
    NULL::boolean AS active,
    NULL::text AS title, NULL::text AS place, NULL::text AS ip, NULL::timestamp with time zone AS first_at, NULL::text AS first_text,
    NULL::bytea AS secret_hash,
    NULL::timestamp with time zone AS expires_at,
    NULL::integer AS id,
    NULL::character varying(64) AS notice_token,
    NULL::character varying(20) AS audit_type,
    NULL::cidr AS network,
    NULL::text AS note,
    NULL::timestamp with time zone AS used_at
   FROM person p
UNION ALL
 SELECT 'logout_all'::character varying(20),
    p.account_id, p.employee_no, p.email, p.name,
    k.code,
    'done'::character varying(20), 'passed'::character varying(20),
    NULL,
    NULL, NULL,
    NULL,
    w.title, w.place, w.ip, k.created_at, NULL,
    NULL,
    NULL,
    k.id,
    k.revoke_token,
    'logout_all'::character varying(20),
    NULL,
    NULL,
    NULL
   FROM access_key.access_key k
     JOIN person p ON (p.employee_no)::text = (k.owner_no)::text
     LEFT JOIN place w ON (w.device)::text = (k.code)::text
  WHERE (k.type)::text = 'logout_all'::text
UNION ALL
 SELECT j.type,
    p.account_id, p.employee_no, p.email, p.name,
    j.code,
    NULL, NULL,
    NULL,
    NULL, NULL,
    (NOT EXISTS ( SELECT 1 FROM access_key.access_key a WHERE (a.type)::text = 'approve'::text AND (a.approved_by)::text = (j.code)::text)
      AND COALESCE(j.expires_at, 'infinity'::timestamp with time zone) > now()
      AND NOT EXISTS ( SELECT 1 FROM access_key.access_key n WHERE (n.type)::text = (j.type)::text AND (n.owner_no)::text = (j.owner_no)::text AND n.id > j.id)),
    NULL, NULL, NULL, j.created_at, NULL,
    NULL,
    j.expires_at,
    j.id,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL
   FROM access_key.access_key j
     JOIN person p ON (p.employee_no)::text = (j.owner_no)::text
  WHERE (j.type)::text = ANY (ARRAY['join_code'::text, 'setup'::text])
UNION ALL
 SELECT s.type,
    NULL, NULL, NULL, NULL,
    s.code,
    NULL, NULL,
    NULL,
    NULL, NULL,
    NOT principal.is_started(),
    NULL, NULL, NULL, s.created_at, NULL,
    NULL,
    NULL,
    s.id,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL
   FROM access_key.access_key s
  WHERE (s.type)::text = 'start'::text
UNION ALL
 SELECT 'ticket'::character varying(20), r.*
   FROM ticket_row r
UNION ALL
 SELECT 'held'::character varying(20), r.*
   FROM ticket_row r
     JOIN me ON r.secret_hash = me.hash AND r.network >>= (me.ip)::inet
UNION ALL
 SELECT 'gate'::character varying(20),
    NULL::integer, NULL::character varying(40), (h.email)::character varying(255), NULL::character varying(100),
    NULL::character varying(64),
    (CASE WHEN NOT principal.is_started() THEN 'Start'
          WHEN (h.step)::text = 'done'::text AND h.active THEN 'Done'
          WHEN (h.step)::text = 'join'::text THEN 'Join'
          WHEN (h.step)::text = 'pending'::text AND h.used_at > access_key.idle_since() THEN 'Pending'
          WHEN (h.answer)::text = 'revoked'::text THEN 'Revoked'
          ELSE 'Login' END)::character varying(20), NULL,
    NULL,
    h.match_number, NULL,
    NULL,
    NULL, NULL, NULL, NULL, NULL,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL,
    h.note,
    NULL
   FROM ( SELECT 1) one
     LEFT JOIN LATERAL ( SELECT r.email, r.step, r.answer, r.active, r.match_number, r.note, r.used_at
           FROM ticket_row r
             JOIN me ON r.secret_hash = me.hash AND r.network >>= (me.ip)::inet
          ORDER BY r.id DESC
         LIMIT 1) h ON true
UNION ALL
 SELECT 'signed'::character varying(20), r.*
   FROM ticket_row r
     JOIN me ON r.secret_hash = me.hash AND r.network >>= (me.ip)::inet
  WHERE r.active
UNION ALL
 SELECT 'my_ticket'::character varying(20), r.*
   FROM ticket_row r
  WHERE r.employee_no = (SELECT p.employee_no FROM person p JOIN me ON p.account_id = me.account_id)
UNION ALL
 SELECT 'device'::character varying(20), r.*
   FROM ticket_row r
  WHERE r.employee_no = (SELECT p.employee_no FROM person p JOIN me ON p.account_id = me.account_id)
    AND r.used_at > access_key.idle_since() AND (r.active OR (r.step)::text = 'pending'::text)
UNION ALL
 SELECT 'notice'::character varying(20),
    p.account_id, m.owner_no, p.email, p.name,
    m.revoke_token,
    'mailbox_back'::character varying(20), NULL,
    NULL,
    NULL, NULL,
    b.used IS NOT TRUE,
    NULL, NULL, NULL, m.created_at, NULL,
    NULL,
    m.created_at + interval '7 days',
    m.id,
    m.revoke_token,
    NULL,
    NULL,
    NULL,
    NULL
   FROM access_key.access_key m
     JOIN person p ON (p.employee_no)::text = (m.owner_no)::text
     CROSS JOIN LATERAL ( SELECT EXISTS ( SELECT 1 FROM access_key.access_key u WHERE (u.type)::text = 'mailbox_back'::text AND (u.owner_no)::text = (m.owner_no)::text AND u.id > m.id) AS used) b
  WHERE (m.type)::text = 'mailbox'::text AND (b.used OR m.created_at > now() - interval '7 days')
UNION ALL
 SELECT 'notice'::character varying(20),
    p.account_id, n.owner_no, p.email, p.name,
    n.revoke_token,
    'logout_all'::character varying(20), NULL,
    NULL,
    NULL, NULL,
    NOT EXISTS ( SELECT 1 FROM access_key.access_key g JOIN person q ON (q.employee_no)::text = (g.owner_no)::text WHERE (g.type)::text = 'logout_all'::text AND (g.code)::text = (n.revoke_token)::text),
    NULL, NULL, NULL, n.created_at, NULL,
    NULL,
    NULL,
    n.id,
    n.revoke_token,
    NULL,
    NULL,
    NULL,
    NULL
   FROM ( SELECT t.id, t.owner_no, t.revoke_token, t.created_at FROM tk t WHERE t.owner_no IS NOT NULL
          UNION ALL
          SELECT k.id, k.owner_no, k.revoke_token, k.created_at FROM access_key.access_key k JOIN person e ON (e.employee_no)::text = (k.owner_no)::text WHERE (k.type)::text = 'logout_all'::text) n
     LEFT JOIN person p ON (p.employee_no)::text = (n.owner_no)::text
UNION ALL
 SELECT 'entry'::character varying(20),
    p.account_id, p.employee_no, p.email, p.name,
    (a.url)::character varying(64),
    NULL, NULL,
    NULL,
    NULL, NULL,
    COALESCE(a.code = ANY (g.codes), false),
    a.title, NULL, NULL, NULL, NULL,
    NULL,
    NULL,
    a.id,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL
   FROM person p
     CROSS JOIN LATERAL ( SELECT array_agg(r.code) AS codes FROM asset_registry.granted_to(p.account_id) r) g
     JOIN asset_registry.entry() a ON (a.type)::text = 'page'::text AND a.url IS NOT NULL AND a.is_active AND a.code IS NOT NULL;

COMMENT ON VIEW access_key.vw_access_key IS '登入主題：人員、登入（票）、登出所有裝置、加入碼、設定連結、開始使用的網址上的代碼、「不是我」連結的權杖，以 type 區分；核准、撤銷從 access_key 的事件列算。這台瀏覽器拿著的票、認得的票、登入的人的票照站台寫進連線設定的 app.ticket、app.ip、app.account_id 挑。';

COMMENT ON COLUMN access_key.vw_access_key.type IS 'gate＝這台瀏覽器打開登入頁該看哪一個畫面（一定有一列）；account＝人員；ticket＝一次登入（票）；held＝這台瀏覽器拿著的票（票根雜湊對到、IP 在票的網段裡，不論走到哪一步）；signed＝認得這台瀏覽器的票（票根雜湊對到、IP 在票的網段裡、票算數）；my_ticket＝登入的人的每一張票；device＝我的裝置（登入的人登入著的、等他核准的）；notice＝安全信「不是我」連結的權杖（code 是權杖）；logout_all＝登出所有裝置；join_code＝加入碼；setup＝設定連結；start＝開始使用的網址上的代碼。held、signed、my_ticket、device 的欄同 ticket；entry＝一個人能不能進一頁，不看現在是誰登入：別的庫連過來問，查的時候指名哪一位、哪一頁。';
COMMENT ON COLUMN access_key.vw_access_key.account_id IS '帳號編號（principal.id）。';
COMMENT ON COLUMN access_key.vw_access_key.employee_no IS '人員 AD。';
COMMENT ON COLUMN access_key.vw_access_key.email IS '信箱；[ticket] 對不到人員時為輸入的信箱。';
COMMENT ON COLUMN access_key.vw_access_key.name IS '姓名。';
COMMENT ON COLUMN access_key.vw_access_key.code IS '編號（access_key.code）。[entry] 哪一頁的網址（控制器/動作）；隱藏中的頁沒有這一列。';
COMMENT ON COLUMN access_key.vw_access_key.step IS '[ticket] 步驟：done 放行、pending 待核准、join 沒有登入著的裝置可以核准、login 未通過；[logout_all] done；[notice] 按了要做的事（寫進 access_key 的 type）：logout_all 登出所有裝置、mailbox_back 換回原本的信箱；[gate] 該看的畫面：Start 還沒有任何人員、Done 這台拿著算數的票、Join 等輸入加入碼、Pending 等核准、Revoked 被撤銷、Login 其他。';
COMMENT ON COLUMN access_key.vw_access_key.answer IS '[ticket] 回覆種類：passed 或拒絕原因（wrong、wrong_known、locked＝黑名單只擋沒登入過的裝置、lifted＝鎖過，現在到期或解除了、blocked＝帳號、信箱或信箱的網域在黑名單上、mismatch＝核准時選錯數字、revoked＝被登出、撤銷或拒絕）。';
COMMENT ON COLUMN access_key.vw_access_key.remaining IS '[ticket] 打錯密碼時，這一次之後再幾次就會被防火牆擋；沒有規則在數的是空的。';
COMMENT ON COLUMN access_key.vw_access_key.match_number IS '[ticket] 核准時要選出的數字。';
COMMENT ON COLUMN access_key.vw_access_key.options IS '[ticket] 核准時的三個選項數字（含正確的那一個）。';
COMMENT ON COLUMN access_key.vw_access_key.active IS '[ticket] 票算數：放行（done）、人員有效、沒有閒置過久、沒登出、之後沒有登出所有裝置、不早於密碼變更；[join_code][setup] 這個人最新的一條、還沒用過、沒過期；[start] 還沒有建過人員；[notice] 這個權杖還沒按過；[entry] 這個人能不能進這一頁。';
COMMENT ON COLUMN access_key.vw_access_key.title IS '[ticket][logout_all] 裝置名稱（瀏覽器、作業系統、型號）；沒有資料是「—」。';
COMMENT ON COLUMN access_key.vw_access_key.place IS '[ticket][logout_all] 地點（城市、區域、國家）；沒有資料是「—」。';
COMMENT ON COLUMN access_key.vw_access_key.ip IS '[ticket][logout_all] IP 位址；沒有資料是「—」。';
COMMENT ON COLUMN access_key.vw_access_key.first_at IS '登入、按下或發出的時刻。';
COMMENT ON COLUMN access_key.vw_access_key.first_text IS '[ticket] 登入的時刻，公司設定的時區，例：2026-12-16 14:30。';
COMMENT ON COLUMN access_key.vw_access_key.secret_hash IS '[ticket] 票根的 SHA-256。';
COMMENT ON COLUMN access_key.vw_access_key.expires_at IS '[join_code] 加入碼到期時刻，空為不限；[setup] 設定連結到期時刻；[notice] 換回原本的信箱的連結到期時刻，登出所有裝置的是空的。';
COMMENT ON COLUMN access_key.vw_access_key.id IS 'access_key 編號。';
COMMENT ON COLUMN access_key.vw_access_key.notice_token IS '安全信「不是我」連結的權杖；寄安全信時照事件的 device（票的編號）來拿。';
COMMENT ON COLUMN access_key.vw_access_key.audit_type IS '要記的登入事件種類（event_log.type）；不用記是空的。';
COMMENT ON COLUMN access_key.vw_access_key.note IS '[ticket] 登入頁在登入那一段寫的那一句（沒過的原因）；放行、被撤銷或沒有原因是空的。';
COMMENT ON COLUMN access_key.vw_access_key.network IS '[ticket] 這一次登入的網段：IPv6 取前 64 位，IPv4 是整個位址；票只在這個網段算數，同一台裝置（裝置憑證）在這個網段核准過、之後沒被撤銷，就認得。';
COMMENT ON COLUMN access_key.vw_access_key.used_at IS '[ticket] 最後一次有人操作的時刻；早於 access_key.idle_since() 的不算登入著，等核准的也不再等。';

GRANT SELECT ON access_key.vw_access_key TO kunigo, mailjob, edgejob;
