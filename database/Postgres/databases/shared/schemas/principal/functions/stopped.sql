-- 停用、刪除了的：每一個被停用或刪除的人員、角色、組織，和是哪一種
CREATE OR REPLACE FUNCTION principal.stopped() RETURNS TABLE(id integer, no text, state text, state_name text, created_at timestamp with time zone)
    LANGUAGE sql STABLE
    AS $$
    SELECT x.id, x.parent_nos[1], k.rule ->> 'state', (k.name)::text, x.created_at
      FROM principal.principal AS x
      JOIN principal.principal AS k ON (k.type)::text = 'stop' AND (k.code)::text = (x.type)::text;
$$;

COMMENT ON FUNCTION principal.stopped() IS '停用、刪除的每一次，一次一列：no 是被停用、刪除的那一個主體的 AD；state 是 suspended（停用）或 deleted（刪除），state_name 是那一種的名稱，照 principal 的 stop 那幾列。「沒停用、沒刪除」都問它有沒有這個 AD。';
