-- 最後是誰改的：公版的資料表寫每一筆最後修改人員
CREATE OR REPLACE FUNCTION event_log.changed_no(page text, target_no text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT (e.actor_no)::text
      FROM event_log.vw_event_log AS e
     WHERE (e.type)::text = 'change' AND (e.page)::text = changed_no.page AND (e.target_no)::text = changed_no.target_no
     ORDER BY e.id DESC LIMIT 1;
$$;

COMMENT ON FUNCTION event_log.changed_no(text, text) IS '一筆最新的那一筆紀錄是誰做的，人員的 AD；page、target_no 同 vw_event_log；沒有紀錄是空的。';
