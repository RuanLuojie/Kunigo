-- 一個來源的紀錄：黑名單擋的是哪一種（位址、人員、網段、紀錄上的一欄），就照那一種找
CREATE OR REPLACE FUNCTION event_log.events_of(kind text, value text) RETURNS TABLE (type character varying, created_at timestamp with time zone, path text, status_code integer, country character, asn text)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
    IF kind = 'ip' THEN
        RETURN QUERY SELECT e.type, e.created_at, e.path, e.status_code, e.country, e.asn FROM event_log.event_log AS e WHERE e.ip_address = value::inet;
    ELSIF kind = 'account' THEN
        RETURN QUERY SELECT e.type, e.created_at, e.path, e.status_code, e.country, e.asn FROM event_log.event_log AS e WHERE e.employee_no = value;
    ELSIF kind = 'network' THEN
        RETURN QUERY SELECT e.type, e.created_at, e.path, e.status_code, e.country, e.asn FROM event_log.event_log AS e WHERE e.ip_address <<= value::inet AND e.created_at > now() - interval '30 days';
    ELSIF EXISTS (SELECT 1 FROM information_schema.columns AS c WHERE c.table_schema = 'event_log' AND c.table_name = 'event_log' AND c.column_name = kind) THEN
        RETURN QUERY EXECUTE format('SELECT e.type, e.created_at, e.path, e.status_code, e.country, e.asn FROM event_log.event_log AS e WHERE e.%I::text = %L AND e.created_at > now() - interval ''30 days''', kind, value);
    END IF;
END;
$$;

COMMENT ON FUNCTION event_log.events_of(text, text) IS '一個來源的紀錄：kind 是黑名單的種類，value 是那一個；ip、account 是全部的紀錄，network 和紀錄上的一欄（例 country）是最近 30 天的；不是紀錄上的種類（例 email_domain）沒有紀錄。';
