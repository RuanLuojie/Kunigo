-- 單號：新增單時接成「種類代碼-年份流水號」，讓人用單號認單
CREATE OR REPLACE FUNCTION request.number_request() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_head character varying := NEW.type || '-' || to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'YYYY');
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('request_no'), hashtext(v_head));

    NEW.request_no := coalesce(NEW.request_no, (
        SELECT v_head || lpad(n.next, greatest(4, length(n.next)), '0')
          FROM (SELECT (coalesce(max(substr(f.request_no, length(v_head) + 1)::integer), 0) + 1)::text AS next FROM request.request AS f WHERE f.request_no LIKE v_head || '%') AS n));

    RETURN NEW;
END;
$$;
