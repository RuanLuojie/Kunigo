-- 記一筆紀錄：一張表的觸發器把登入的人做的一件事記成 event_log 的一列 change
CREATE OR REPLACE FUNCTION event_log.log_change(page text, target_no text, target_name text, action text, changes jsonb) RETURNS void
    LANGUAGE sql
    AS $$
    SELECT event_log.record(jsonb_build_object(
               'type', 'change',
               'target', left(target_name, 255),
               'trace_id', COALESCE(NULLIF(left(current_setting('app.trace', true), 64), ''), 'tx' || txid_current()),
               'message', jsonb_build_object('page', page, 'no', target_no, 'action', action, 'changes', changes, 'account', current_setting('app.account_id', true))::text));
$$;

COMMENT ON FUNCTION event_log.log_change(text, text, text, text, jsonb) IS '記一筆畫面上的紀錄：哪一頁（page）、哪一筆（編號、當時的名稱）、做了什麼（action）、改了哪些欄位（changes：一個欄位一項 name、from、to）；誰做的是連線設定 app.account_id 的那一位、用的裝置是 app.login 的那一次登入、名稱是 app.device，同一個操作是連線設定 app.trace（沒有就是同一個交易）。';
