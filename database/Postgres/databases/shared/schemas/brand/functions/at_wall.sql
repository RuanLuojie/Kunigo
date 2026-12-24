-- 時刻：讓人員照公司時區填的日期時間變成那個時刻
CREATE OR REPLACE FUNCTION brand.at_wall(wall text) RETURNS timestamp with time zone
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE WHEN pg_input_is_valid(wall, 'timestamp') THEN wall::timestamp AT TIME ZONE brand.time_zone() ELSE '-infinity'::timestamptz END;
$$;

COMMENT ON FUNCTION brand.at_wall(text) IS '日期時間（例：2026-12-16T14:30）照公司設定的時區是哪一個時刻；不是日期時間的是 -infinity，存的時候會被當成太早擋下。';

