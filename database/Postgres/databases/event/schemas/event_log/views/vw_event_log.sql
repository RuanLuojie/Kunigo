-- 發生過的事：event_log 全部欄位，多一欄 kind（這件事的種類，請求分到細的那一種，照 request_kind）
CREATE VIEW event_log.vw_event_log WITH (security_invoker = true) AS
 SELECT e.*,
    event_log.request_kind(e.type, e.method, e.status_code, e.fetch_dest, e.response_type) AS kind
   FROM event_log.event_log AS e;

COMMENT ON VIEW event_log.vw_event_log IS '發生過的事；kind 是這件事的種類，請求分成 request.page、request.part、request.action、request.miss、asset，其他照 type。偵測規則看的欄位就是這支 view 的欄位。';

COMMENT ON COLUMN event_log.vw_event_log.kind IS '這件事的種類（event_log.request_kind）：請求分成 request.page＝開頁、request.part＝頁面上的程式另外抓的、request.action＝動作、request.miss＝不存在的網址、asset＝靜態檔；其他照 type。';

GRANT SELECT ON TABLE event_log.vw_event_log TO kunigo;
