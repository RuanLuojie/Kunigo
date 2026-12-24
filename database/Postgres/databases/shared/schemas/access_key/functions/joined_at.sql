-- 什麼時候加入：紀錄上寫出是哪一台，兩台一樣的電腦也分得出來
CREATE OR REPLACE FUNCTION access_key.joined_at(ticket text) RETURNS timestamp with time zone
    LANGUAGE sql STABLE
    AS $$
    SELECT max(a.created_at)
      FROM access_key.access_key AS l
      JOIN access_key.access_key AS d ON (d.type)::text = 'login' AND (d.owner_no)::text = (l.owner_no)::text AND (d.code = l.code OR (d.device_hash = l.device_hash AND d.id < l.id))
      JOIN access_key.access_key AS a ON (a.type)::text = 'approve' AND (a.target_code)::text = (d.code)::text
     WHERE (l.type)::text = 'login' AND (l.code)::text = joined_at.ticket;
$$;

COMMENT ON FUNCTION access_key.joined_at(text) IS '一次登入（票的編號）用的那一台裝置最近一次加入（核准）是什麼時候；沒有這次登入的是空的。';
