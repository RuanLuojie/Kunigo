-- 補上算得出來的：一件事從哪裡來、是誰、是不是陌生裝置和新國家，讓每一種紀錄都帶齊
CREATE OR REPLACE FUNCTION event_log.weigh(facts jsonb) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
    ip inet := (facts ->> 'ip_address')::inet;
    who text := facts ->> 'employee_no';
    kind text := facts ->> 'type';
    ticket text := facts ->> 'device';
    place text := ip_range.country_of(ip);
    network text := ip_range.asn_of(ip);
    answered integer := (facts ->> 'status_code')::integer;
BEGIN
    RETURN jsonb_build_object(
        'country', place,
        'asn', network,
        'from_cloud', CASE WHEN network IS NOT NULL THEN ip_range.is_cloud(network) END,
        'kind', CASE WHEN kind <> 'request' THEN kind
                     WHEN answered = 404 AND lower(substring(facts ->> 'referer' FROM '^[a-zA-Z]+://([^/?#]+)')) = lower(facts ->> 'host') THEN 'request.lack'
                     WHEN answered = 404 THEN 'request.miss'
                     WHEN answered < 400 AND lower(facts ->> 'response_type') ~ '^(text/css|text/javascript|application/javascript|image/|font/|application/manifest\+json)' THEN 'asset'
                     WHEN answered IS NULL THEN NULL
                     WHEN upper(facts ->> 'method') NOT IN ('GET', 'HEAD') THEN 'request.action'
                     WHEN lower(facts ->> 'fetch_dest') = 'empty' THEN 'request.part'
                     ELSE 'request.page' END,
        'result', COALESCE(facts ->> 'result', CASE WHEN kind IN ('error', 'login_failed', 'login_blocked') THEN 'failed'
                                                    WHEN kind IN ('login', 'device_request', 'join_request', 'mail_in', 'mail_out') THEN 'ok'
                                                    WHEN kind = 'request' THEN CASE WHEN answered >= 400 THEN 'failed' WHEN answered IS NOT NULL THEN 'ok' END END),
        'role', CASE WHEN who IS NOT NULL THEN principal.roles_of(who) END,
        'new_country', CASE WHEN who IS NOT NULL AND place IS NOT NULL THEN access_key.is_new_country(who, place, CASE WHEN kind IN ('device_add', 'device_join') THEN ticket ELSE '' END) END,
        'new_device', CASE WHEN kind = 'vault_open' THEN NOT access_key.has_opened(who, ticket)
                           WHEN kind IN ('device_request', 'join_request', 'device_add', 'device_join', 'device_refused') THEN true
                           WHEN kind IN ('login', 'login_failed', 'login_blocked') THEN NOT access_key.is_known(who, ip, access_key.device_of(ticket))
                           WHEN who IS NOT NULL AND kind NOT IN ('mail_in', 'mail_out') THEN false END);
END;
$$;

COMMENT ON FUNCTION event_log.weigh(jsonb) IS '照一件事的欄位（facts）算出 country、asn、from_cloud、kind、result、role、new_country、new_device；kind 是事件的種類：請求照狀態碼、從哪一頁來、回的內容種類、方法、Sec-Fetch-Dest 分成 request.lack、request.miss、asset、request.action、request.part、request.page，還沒處理完時是空的，不是請求的照原本的 type。寫進 event_log 之前和站台處理請求之前都照它。';

GRANT EXECUTE ON FUNCTION event_log.weigh(jsonb) TO kunigo;
