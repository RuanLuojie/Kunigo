-- 單號與起始狀態：新增時單號接成 前綴-年份四碼流水號，每一條流水每年從 0001 起算；沒給狀態就是這種單的第一格。
-- 前綴是這張單的種類代碼（服務單是 T）。
-- 同一條流水同時開單時以交易鎖排隊，流水號不重複。
CREATE FUNCTION request.number_request() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_head character varying := NEW.type || '-' || to_char(now(), 'YYYY');
BEGIN
    PERFORM pg_advisory_xact_lock(hashtext('request_no'), hashtext(v_head));

    NEW.request_no := coalesce(NEW.request_no, (
        SELECT v_head || lpad((coalesce(max(substr(f.request_no, length(v_head) + 1)::integer), 0) + 1)::text, 4, '0')
          FROM request.request AS f
         WHERE f.request_no LIKE v_head || '%'));

    NEW.status := coalesce(NEW.status, (
        SELECT s.code FROM request.fixed_option() AS s WHERE s.kind = 'status' AND s.parent = NEW.type ORDER BY s.sort_order LIMIT 1));

    RETURN NEW;
END;
$$;

