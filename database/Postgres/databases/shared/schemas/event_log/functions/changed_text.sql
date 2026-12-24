-- 最後修改時間：公版的資料表寫每一筆最後什麼時候改的
CREATE OR REPLACE FUNCTION event_log.changed_text(page text, target_no text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT e.created_text
      FROM event_log.vw_event_log AS e
     WHERE (e.type)::text = 'change' AND (e.page)::text = changed_text.page AND (e.target_no)::text = changed_text.target_no
     ORDER BY e.id DESC LIMIT 1;
$$;

COMMENT ON FUNCTION event_log.changed_text(text, text) IS '一筆最新的那一筆紀錄是什麼時候，公司設定的時區，2026-12-14 14:30 的格式；page、target_no 同 vw_event_log；沒有紀錄是空的。';
