-- 是不是停用：一種事件算不算停用、刪除
CREATE OR REPLACE FUNCTION principal.is_stop(type text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM principal.principal AS k WHERE (k.type)::text = 'stop' AND (k.code)::text = is_stop.type);
$$;

COMMENT ON FUNCTION principal.is_stop(text) IS '這一種事件是不是停用的種類（principal 的 stop 那幾列）之一；principal 的觸發器照它決定要不要做停用、刪除之後的事。';
