-- 照規則處理：一件事符合的每一條規則記一次，滿了次數就擋、寄信
CREATE OR REPLACE FUNCTION event_log.judge_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    facts jsonb := to_jsonb(NEW);
    seat text := CASE family(NEW.ip_address) WHEN 6 THEN (ip_range.network_of(NEW.ip_address))::text ELSE host(NEW.ip_address) END;
    rule record;
    hit bigint;
    tally record;
BEGIN
    FOR rule IN
        SELECT r.id, r.title, r.split_by, r.max_count, r.own_count, r.blocks, r.spares_used, r.new_device_only, r.hold_seconds, r.notice_code, r.id = ANY (NEW.matched) AS occurs, k.value, lower(facts ->> (r.count_by)::text) AS item,
               CASE WHEN r.block_by IS NULL THEN event_log.block_type((NEW.type)::text, (r.group_by)::text) WHEN family(NEW.ip_address) = 6 THEN 'network' ELSE 'ip' END AS block_type,
               CASE WHEN r.block_by IS NULL THEN k.value ELSE seat END AS block_value
          FROM detection_rule.vw_detection_rule AS r
         CROSS JOIN LATERAL (SELECT event_log.source_of(facts, (r.group_by)::text, r.ipv4_prefix, r.ipv6_prefix) AS value) AS k
         WHERE (r.id = ANY (NEW.matched) OR NEW.kind = ANY (r.cleared_by))
           AND k.value IS NOT NULL
           AND (r.count_by IS NULL OR facts ->> (r.count_by)::text IS NOT NULL)
           AND (r.max_count = 1 OR (NEW.blocked_by IS NULL AND NEW.created_at > now() - make_interval(secs => r.window_seconds)))
         ORDER BY r.hold_seconds DESC NULLS FIRST, r.id
    LOOP
        hit := detection_count.count_hit(rule.id, concat_ws(' ', rule.value, left(facts ->> (rule.split_by)::text, 100)), rule.item, NOT rule.occurs, rule.block_value, (NEW.trace_id)::text, NEW.id);
        CONTINUE WHEN NOT rule.occurs;
        SELECT t.* INTO tally FROM detection_count.tally(hit) AS t;

        IF rule.blocks AND rule.block_type IS NOT NULL AND tally.n >= rule.max_count AND tally.own >= COALESCE(rule.own_count, 1)
           AND NOT (rule.block_type IN ('ip', 'network') AND ip_range.is_ours(NEW.ip_address)) AND NOT (rule.spares_used AND EXISTS (SELECT 1 FROM event_log.event_log AS e
                                                  WHERE e.ip_address BETWEEN host(network(ip_range.network_of(NEW.ip_address)))::inet AND host(broadcast(ip_range.network_of(NEW.ip_address)))::inet
                                                    AND (e.type)::text = 'request' AND e.employee_no IS NOT NULL AND e.created_at > now() - interval '7 days')) THEN
            PERFORM block_list.block(rule.block_type, rule.block_value, (rule.title)::text, rule.id, date_trunc('second', now()) + make_interval(secs => rule.hold_seconds), rule.new_device_only);
        END IF;

        IF rule.notice_code IS NOT NULL AND tally.n = rule.max_count AND tally.is_new THEN
            PERFORM mail.queue((p.email)::text, (rule.notice_code)::text,
                   jsonb_strip_nulls(jsonb_build_object(
                       'name', p.name,
                       'device', COALESCE(NEW.device_name, NEW.user_agent, '—'),
                       'place', ip_range.place_name(NEW.city, NEW.region, (NEW.country)::text),
                       'ip', COALESCE(host(NEW.ip_address), '—'),
                       'time', to_char(NEW.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
                       'count', (tally.n)::text,
                       'token', COALESCE(NEW.notice_token, access_key.notice_of((NEW.device)::text)))))
              FROM principal.vw_principal AS p
             WHERE (p.type)::text = 'user' AND (p.employee_no)::text = (NEW.employee_no)::text AND p.email IS NOT NULL
             LIMIT 1;
        END IF;
    END LOOP;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION event_log.judge_event() IS '寫進 event_log 之後，照規則處理：符合的每一條規則（matched）照它分開數的對象記一次，數起來滿了次數就把對象交給 block_list.block，要寄信的在剛滿的那一次排給事件的本人；規則寫的歸零的事（cleared_by）讓之前的不算。已經被擋下的只算滿 1 次的規則；收到的信擋的是寄件人（event_log.block_type）；自己人的位址不擋；規則寫了不擋有人用著的 IP 的，最近 7 天有人登入著從這個 IP（IPv6 是同一段 /64）送過請求就不擋。';
