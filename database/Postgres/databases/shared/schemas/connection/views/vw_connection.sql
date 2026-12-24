-- 連線資訊：讓 Kunigo.EdgeJob 和監控台設定拿到 Cloudflare 的網址、權杖、連接的狀態
CREATE VIEW connection.vw_connection WITH (security_invoker = true) AS
SELECT c.id,
       c.type,
       c.name,
       c.url,
       c.auth_url,
       c.relay_url,
       c.client_id,
       c.scope,
       c.is_active,
       public.pgp_sym_decrypt(g.secret, current_setting('app.edge_key')) AS secret,
       public.pgp_sym_decrypt(g.refresh, current_setting('app.edge_key')) AS refresh,
       g.id AS grant_id,
       g.client_id AS grant_client_id,
       g.scope AS grant_scope,
       g.cf_account_id,
       g.cf_account_name,
       g.linked_at,
       g.expires_at,
       s.link,
       (CASE WHEN x.refused THEN COALESCE(NULLIF(t.reason, ''), 'Cloudflare 收回了授權')
             WHEN s.link = 'refused' THEN '這一版的 Kunigo 多了權限' END) AS link_reason,
       COALESCE(NOT x.refused AND g.expires_at > now(), false) AS reachable,
       COALESCE(c.is_active AND NOT x.refused AND g.expires_at > now(), false) AS usable,
       COALESCE(NOT x.refused AND g.expires_at < now() + interval '5 minutes' AND t.is_running IS NOT TRUE, false) AS refresh_due,
       COALESCE(t.attempt, 0) + 1 AS attempt,
       GREATEST(c.updated_at, g.linked_at) AS changed_at,
       (CASE WHEN c.is_active THEN encode(public.hmac('mark ' || g.id || ' ' || extract(epoch FROM g.linked_at), current_setting('app.edge_key'), 'sha256'), 'hex') END) AS mark,
       c.created_at,
       c.updated_at
  FROM connection.connection AS c
  LEFT JOIN connection.connection AS g ON g.type = 'grant' AND g.connection_id = c.id
  LEFT JOIN LATERAL (SELECT a.attempt, r.outcome, r.reason, r.created_at AS ended_at, r.id IS NULL AND a.expires_at > now() AS is_running
                       FROM connection.connection AS a
                       LEFT JOIN connection.connection AS r ON r.type = 'result' AND r.connection_id = a.connection_id AND r.attempt = a.attempt
                      WHERE a.type = 'start' AND a.connection_id = g.connection_id
                      ORDER BY a.attempt DESC LIMIT 1) AS t ON true
 CROSS JOIN LATERAL (SELECT COALESCE(t.outcome = 'refused' AND t.ended_at > g.linked_at, false) AS refused) AS x
 CROSS JOIN LATERAL (SELECT CASE WHEN g.id IS NULL THEN 'none'
                                 WHEN x.refused OR NOT string_to_array(g.scope, ' ') @> string_to_array(c.scope, ' ') THEN 'refused'
                                 ELSE 'on' END AS link) AS s
 WHERE c.type NOT IN ('grant', 'start', 'result');

COMMENT ON VIEW connection.vw_connection IS '連 Cloudflare 用的資訊，一個連線一列；secret、refresh 是解開的。';

COMMENT ON COLUMN connection.vw_connection.client_id IS 'Kunigo 在 Cloudflare 登記的用戶端代號，連接時用。';

COMMENT ON COLUMN connection.vw_connection.scope IS '這一版 Kunigo 要的權限，連接時用。';

COMMENT ON COLUMN connection.vw_connection.secret IS '帶給 Cloudflare 的權杖，解開的原文；還沒連接是空的。';

COMMENT ON COLUMN connection.vw_connection.refresh IS '跟 Cloudflare 換新權杖用的那一把，解開的原文。';

COMMENT ON COLUMN connection.vw_connection.grant_id IS '它的授權那一列的 id；還沒連接是空的。';

COMMENT ON COLUMN connection.vw_connection.grant_client_id IS '這份授權是用哪一個用戶端代號拿到的，換新權杖時要帶。';

COMMENT ON COLUMN connection.vw_connection.grant_scope IS '管理員同意了的權限。';

COMMENT ON COLUMN connection.vw_connection.link IS '連接的狀態：none＝還沒連接；on＝已連接；refused＝要重新連接（Cloudflare 收回了授權，或這一版多了權限）。';

COMMENT ON COLUMN connection.vw_connection.link_reason IS '要重新連接的原因。';

COMMENT ON COLUMN connection.vw_connection.reachable IS '權杖現在能用，停用也算：停用時還要用它把 Cloudflare 上的規則拿掉。';

COMMENT ON COLUMN connection.vw_connection.usable IS '現在能對 Cloudflare 做事：啟用中、權杖能用。';

COMMENT ON COLUMN connection.vw_connection.refresh_due IS '該換新了：權杖 5 分鐘內到期、沒有別的程式正在換。';

COMMENT ON COLUMN connection.vw_connection.attempt IS '該換新時，這一次是第幾次。';

COMMENT ON COLUMN connection.vw_connection.mark IS '訪客的線索那條規則帶的一組字，只有 Kunigo 和這個 Cloudflare 帳號知道；再連接一次就換一組；還沒連接、停用是空的。';

COMMENT ON COLUMN connection.vw_connection.changed_at IS '管理員最近一次連接、停用或啟用的時刻；換新權杖不算。';

GRANT SELECT ON connection.vw_connection TO kunigo, edgejob;
