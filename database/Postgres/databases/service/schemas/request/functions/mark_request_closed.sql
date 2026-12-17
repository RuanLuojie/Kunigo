-- 結案的時刻照狀態寫：改到結案那幾格時寫上（已經有就留著），改回未結案就清空。
CREATE FUNCTION request.mark_request_closed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.closed_at := (SELECT coalesce(OLD.closed_at, now()) FROM request.fixed_option() AS s WHERE s.kind = 'status' AND s.parent = NEW.type AND s.code = NEW.status AND s.is_closed);
    RETURN NEW;
END;
$$;

