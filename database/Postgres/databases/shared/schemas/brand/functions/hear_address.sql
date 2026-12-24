-- 檢查網域的那一次請求走到站台了：記下它打的網域、認出來的訪客
CREATE OR REPLACE FUNCTION brand.hear_address(code text, host text, ip inet) RETURNS void
    LANGUAGE sql
    AS $$
    SELECT event_log.record(jsonb_build_object('type', 'address', 'target', a.target, 'notice_token', a.notice_token, 'device', a.device, 'host', hear_address.host, 'ip_address', hear_address.ip))
      FROM event_log.vw_event_log AS a
     WHERE (a.type)::text = 'address_ask' AND (a.notice_token)::text = hear_address.code AND a.created_at > now() - interval '10 minutes'
       AND NOT EXISTS (SELECT 1 FROM event_log.vw_event_log AS r WHERE (r.type)::text = 'address' AND (r.notice_token)::text = hear_address.code);
$$;

COMMENT ON FUNCTION brand.hear_address(text, text, inet) IS '記一件 address：代碼 code 的那一次檢查走到站台了，帶來的網域是 host、認出來的訪客是 ip；代碼不對、用過、過期的不記。';

GRANT EXECUTE ON FUNCTION brand.hear_address(text, text, inet) TO kunigo;
