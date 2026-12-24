-- 記一件事：發生了什麼，連同當次請求的每一項，寫成事件紀錄的一列
CREATE OR REPLACE FUNCTION event_log.record(entry jsonb) RETURNS void
    LANGUAGE sql
    AS $$
    INSERT INTO event_log.event_log
    SELECT e.*
      FROM jsonb_populate_record(NULL::event_log.event_log,
               jsonb_build_object('site', COALESCE(NULLIF(left(current_setting('application_name'), 20), ''), 'database'), 'device', NULLIF(current_setting('app.login', true), ''), 'device_name', NULLIF(current_setting('app.device', true), '')) || COALESCE(NULLIF(current_setting('app.visit', true), '')::jsonb, '{}') || entry) AS e;
$$;

COMMENT ON FUNCTION event_log.record(jsonb) IS '記一件發生過的事：entry 是 event_log 的欄名對到值；沒給的照連線設定 app.visit（當次請求的每一項，站台每次開連線都寫），裝置照登入著的那一次（app.login、app.device）；都沒有的留空；寫進去之後照偵測規則判斷。';

GRANT EXECUTE ON FUNCTION event_log.record(jsonb) TO kunigo, edgejob, mailjob;
