-- 一位人員最近有沒有用過：黑名單要擋的東西是不是他自己正在用的
CREATE OR REPLACE FUNCTION event_log.used_by(who text, kind text, value text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM event_log.event_log AS e
                    WHERE e.employee_no = used_by.who AND e.created_at > now() - interval '30 days'
                      AND CASE used_by.kind WHEN 'ip' THEN host(e.ip_address) = used_by.value WHEN 'network' THEN e.ip_address <<= (used_by.value)::inet
                                            WHEN 'country' THEN e.country = used_by.value WHEN 'user_agent' THEN e.user_agent = used_by.value WHEN 'path' THEN e.path = used_by.value END);
$$;

COMMENT ON FUNCTION event_log.used_by(text, text, text) IS '人員 who（AD）最近 30 天有沒有用過這個 IP、網段、國家、瀏覽器識別字、路徑；kind 是黑名單的種類，別的種類是沒有。';
