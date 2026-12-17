-- event_log 每新增一件，照每一條啟用中、算這種事件的偵測規則：
-- 1. 看內容的（content）：規則指的那一欄（vw_event_log 的任何一欄）原樣或解開編碼一次，轉小寫後包含規則那段字，就中，一次就算；
-- 事件的種類照 event_log.request_kind 算（請求分成 request.page、request.part、request.action、request.miss、asset）；
-- 規則算的種類也包含它底下的種類（例 request 也算 request.page，asset 不在 request 底下）。
-- 2. 數次數的（count）：這件事符合規則（種類、對象、狀態碼、在時間窗裡，以及裝置、網段、國家算不算新）就在它發生的那一秒加一，
--    加總這一組在時間窗內的格子，超過就中；
-- 3. 中了要擋的（blocks）：還擋著的只延長期限（永久的不動），到期或解除了的重新擋，還不在名單上的才寫進去；
--    期限取到秒，同一秒裡的事算出同一個期限，名單上那一列一秒最多改一次，同一個對象被灌流量時不用排隊等它；
-- 4. 中了要寄信的（notice_code）：剛跨過門檻的那一件，排一封安全信給事件的本人；
-- 5. 這幾條規則過了時間窗的格子刪掉（每一格只刪一次）。
-- 每一件事的花費只跟規則條數與時間窗的秒數有關，不隨流量變大；只有要寄信時才連到 person、mail。
-- 安全信的裝置名稱、「不是我」連結的權杖照事件自己帶的寫，不回頭查 access 庫（登入那一筆還沒寫定時也拿得到）。
-- 以擁有者的權限判定：別的帳號（例：access 庫經外部表）寫進來的事件也照同一套規則算。
CREATE FUNCTION event_log.judge_event() RETURNS trigger
    LANGUAGE plpgsql
    SECURITY DEFINER
    SET search_path = dbo, pg_temp
    AS $$
DECLARE
    -- 這件事的每一欄，加上種類（kind）；規則看哪一欄、照哪一欄分開數，都從這裡拿
    facts jsonb := to_jsonb(NEW) || jsonb_build_object('kind', event_log.request_kind(NEW.type, NEW.method, NEW.status_code, NEW.fetch_dest, NEW.response_type));
    event_kind text := facts ->> 'kind';
    notices jsonb;
    one jsonb;
BEGIN
    WITH matched AS (
        -- 這件事符合的每一條規則，與它在那條規則下的對象
        SELECT r.id AS rule_id, r.type AS rule_type, r.group_by AS type, k.key_value AS value, r.title, r.window_seconds, COALESCE(r.max_count, 0) AS max_count,
               r.blocks, r.notice_code,
               date_trunc('second', now()) + make_interval(secs => r.hold_seconds) AS expires_at
          FROM detection_rule.detection_rule AS r
          -- 這件事的每一種「種類與值」；網段照這件事的位址是 IPv4 還是 IPv6 取規則的前綴長度，信箱網域取 target 的 @ 後面
         -- 照哪一欄分開數：ip、network（照規則的前綴切網段）、account（人員）、email_domain（信箱 @ 後面）另外算，其他就是那一欄的值
         CROSS JOIN LATERAL (SELECT CASE (r.group_by)::text
                                        WHEN 'ip' THEN host(NEW.ip_address)
                                        WHEN 'network' THEN network(set_masklen(NEW.ip_address, (SELECT v.prefix FROM (VALUES (4, r.ipv4_prefix), (6, r.ipv6_prefix)) AS v(family, prefix) WHERE v.family = family(NEW.ip_address))))::text
                                        WHEN 'account' THEN (NEW.employee_no)::text
                                        WHEN 'email_domain' THEN nullif(split_part(NEW.target, '@', 2), '')
                                        ELSE facts ->> (r.group_by)::text
                                    END AS key_value) AS k
         WHERE r.is_active
           -- 規則寫的種類，或它底下的種類（例 request 也算 request.page）
           AND (event_kind = r.event_type OR starts_with(event_kind, r.event_type || '.'))
           AND (r.target IS NULL OR NEW.target = r.target)
           AND (r.status_code IS NULL OR NEW.status_code = r.status_code)
           AND k.key_value IS NOT NULL
           -- 看請求內容的：原樣或解開網址編碼一次，轉小寫後包含那段字；數次數的：只算時間窗裡的事（補登的舊事件不算）
           AND ((r.type)::text <> 'content'
                OR detection_rule.contains(facts ->> (r.field)::text, r.pattern))
           AND ((r.type)::text <> 'count' OR NEW.created_at > now() - make_interval(secs => r.window_seconds))
           -- 這件事的裝置、網段、國家算不算新：這個人本來就有紀錄，而這個裝置、網段、國家是後來才第一次出現、距這件事不到規則的秒數。
           -- 這個人第一次出現時沒有東西可比，不算新。
           AND (r.new_device_seconds IS NULL
                OR (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no AND event_log.device_name(p.ua_brands, p.platform, p.model, p.user_agent) = event_log.device_name(NEW.ua_brands, NEW.platform, NEW.model, NEW.user_agent))
                   > (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no)
                   AND NEW.created_at - (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no AND event_log.device_name(p.ua_brands, p.platform, p.model, p.user_agent) = event_log.device_name(NEW.ua_brands, NEW.platform, NEW.model, NEW.user_agent)) < make_interval(secs => r.new_device_seconds))
           AND (r.new_network_seconds IS NULL
                OR (SELECT min(p.created_at)
                      FROM event_log.event_log AS p
                     WHERE p.employee_no = NEW.employee_no
                       AND family(p.ip_address) = family(NEW.ip_address)
                       AND network(set_masklen(p.ip_address, (SELECT v.prefix FROM (VALUES (4, r.ipv4_prefix), (6, r.ipv6_prefix)) AS v(family, prefix) WHERE v.family = family(NEW.ip_address))))
                         = network(set_masklen(NEW.ip_address, (SELECT v.prefix FROM (VALUES (4, r.ipv4_prefix), (6, r.ipv6_prefix)) AS v(family, prefix) WHERE v.family = family(NEW.ip_address)))))
                   > (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no)
                   AND NEW.created_at - (SELECT min(p.created_at)
                                           FROM event_log.event_log AS p
                                          WHERE p.employee_no = NEW.employee_no
                                            AND family(p.ip_address) = family(NEW.ip_address)
                                            AND network(set_masklen(p.ip_address, (SELECT v.prefix FROM (VALUES (4, r.ipv4_prefix), (6, r.ipv6_prefix)) AS v(family, prefix) WHERE v.family = family(NEW.ip_address))))
                                              = network(set_masklen(NEW.ip_address, (SELECT v.prefix FROM (VALUES (4, r.ipv4_prefix), (6, r.ipv6_prefix)) AS v(family, prefix) WHERE v.family = family(NEW.ip_address))))) < make_interval(secs => r.new_network_seconds))
           AND (r.new_country_seconds IS NULL
                OR (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no AND p.country = NEW.country)
                   > (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no)
                   AND NEW.created_at - (SELECT min(p.created_at) FROM event_log.event_log AS p WHERE p.employee_no = NEW.employee_no AND p.country = NEW.country) < make_interval(secs => r.new_country_seconds))
    ), counted AS (
        -- 數次數的：時間窗內已經記下的件數，加上這一件；看請求內容的一次就算（1 件）
        SELECT m.*,
               CASE WHEN (m.rule_type)::text = 'count'
                    THEN (SELECT coalesce(sum(c.hits), 0)
                            FROM detection_count.detection_count AS c
                           WHERE c.rule_id = m.rule_id
                             AND c.value = m.value
                             AND c.bucket_at > now() - make_interval(secs => m.window_seconds)) + 1
                    ELSE 1 END AS n
          FROM matched AS m
    ), hit AS (
        -- 要擋的：同一件事可能讓幾條規則命中同一個對象，併成一列，期限取最長的（永久最長），理由與規則取期限最長的那一條
        SELECT c.type,
               c.value,
               (array_agg(c.title ORDER BY coalesce(c.expires_at, 'infinity') DESC, c.rule_id))[1] AS title,
               (array_agg(c.rule_id ORDER BY coalesce(c.expires_at, 'infinity') DESC, c.rule_id))[1] AS rule_id,
               nullif(max(coalesce(c.expires_at, 'infinity')), 'infinity') AS expires_at
          FROM counted AS c
         WHERE c.blocks AND c.n > c.max_count
         GROUP BY c.type, c.value
    ), extended AS (
        -- 還擋著的：期限往後延，永久的不動；已經到期或解除的：從現在重新擋，理由和規則換成這一次的
        UPDATE block_list.block_list AS b
           SET expires_at = h.expires_at,
               lifted_at = NULL,
               reason = CASE WHEN o.is_open THEN b.reason ELSE h.title END,
               rule_id = CASE WHEN o.is_open THEN b.rule_id ELSE h.rule_id END,
               blocked_by = CASE WHEN o.is_open THEN b.blocked_by END,
               blocked_at = CASE WHEN o.is_open THEN b.blocked_at ELSE now() END
          FROM hit AS h,
               block_list.block_list AS n
         CROSS JOIN LATERAL (SELECT n.lifted_at IS NULL AND (n.expires_at IS NULL OR n.expires_at > now()) AS is_open) AS o
         WHERE n.id = b.id
           AND b.type = h.type
           AND b.value = h.value
           AND (NOT o.is_open OR (b.expires_at IS NOT NULL AND (h.expires_at IS NULL OR h.expires_at > b.expires_at)))
        RETURNING b.id
    ), listed AS (
        -- 還不在名單上：寫進去；同一刻別的事件先寫進去了就算了
        INSERT INTO block_list.block_list (type, value, reason, rule_id, expires_at)
        SELECT h.type, h.value, h.title, h.rule_id, h.expires_at
          FROM hit AS h
         WHERE NOT EXISTS (SELECT 1 FROM block_list.block_list AS b WHERE b.type = h.type AND b.value = h.value)
        ON CONFLICT (type, value) DO NOTHING
        RETURNING id
    ), bumped AS (
        -- 數次數的規則：這一秒的格子加一
        INSERT INTO detection_count.detection_count AS c (rule_id, value, bucket_at, hits)
        SELECT m.rule_id, m.value, date_trunc('second', NEW.created_at), 1
          FROM matched AS m
         WHERE (m.rule_type)::text = 'count'
        ON CONFLICT (rule_id, value, bucket_at) DO UPDATE
           SET hits = c.hits + 1
        RETURNING c.rule_id
    ), pruned AS (
        -- 這幾條規則過了時間窗的格子刪掉
        DELETE FROM detection_count.detection_count AS c
         USING (SELECT DISTINCT m.rule_id, m.window_seconds FROM matched AS m WHERE (m.rule_type)::text = 'count') AS s
         WHERE c.rule_id = s.rule_id
           AND c.bucket_at <= now() - make_interval(secs => s.window_seconds)
        RETURNING c.rule_id
    )
    -- 要寄安全信的：剛好跨過門檻的那一件才寄（超過之後再發生的不重寄）；同一條規則同一件事只寄一封
    SELECT jsonb_agg(DISTINCT jsonb_build_object('notice_code', c.notice_code, 'count', c.n))
      INTO notices
      FROM counted AS c
     WHERE c.notice_code IS NOT NULL AND c.n = c.max_count + 1;

    -- 排安全信給事件的本人：名字、信箱從 person 拿；裝置名稱、「不是我」連結照事件帶的，事件沒帶權杖（例 登出所有裝置）就沒有連結；沒對到人就不寄
    IF notices IS NOT NULL AND NEW.employee_no IS NOT NULL THEN
        FOR one IN SELECT * FROM jsonb_array_elements(notices) LOOP
            INSERT INTO mail.mail (recipients, template_id, template_variables)
            SELECT ARRAY[(p.email)::text], one ->> 'notice_code',
                   jsonb_strip_nulls(jsonb_build_object(
                       'name', detection_rule.html((p.name)::text),
                       'device', detection_rule.html(COALESCE(NEW.device_name, NEW.user_agent, '—')),
                       'place', detection_rule.html(COALESCE(NULLIF(concat_ws(', ', NEW.city, NEW.region, (NEW.country)::text), ''), '—')),
                       'ip', detection_rule.html(COALESCE(host(NEW.ip_address), '—')),
                       'time', to_char(NEW.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'),
                       'count', one ->> 'count',
                       'link', detection_rule.html(COALESCE(current_setting('app.not_me_url', true), '') || '?token=' || NEW.notice_token)))
              FROM principal.vw_principal AS p
             WHERE (p.type)::text = 'user' AND (p.employee_no)::text = (NEW.employee_no)::text AND p.email IS NOT NULL
             LIMIT 1;
        END LOOP;
    END IF;

    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION event_log.judge_event() IS '偵測判定：event_log 每新增一件，照每一條啟用中的偵測規則判定；看請求內容的包含那段字就中，數次數的在 detection_count 那一秒加一、加總時間窗超過就中；中了要擋的把對象寫進 block_list（已在名單上就延長），要寄信的在剛跨過門檻那一件排安全信給本人；過了時間窗的格子順手刪掉。';
