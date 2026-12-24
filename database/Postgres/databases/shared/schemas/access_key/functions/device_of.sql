-- 哪一台裝置：一次登入用的是哪一台
CREATE OR REPLACE FUNCTION access_key.device_of(ticket text) RETURNS bytea
    LANGUAGE sql STABLE
    AS $$
    SELECT l.device_hash FROM access_key.access_key AS l WHERE (l.type)::text = 'login' AND (l.code)::text = device_of.ticket;
$$;

COMMENT ON FUNCTION access_key.device_of(text) IS '一次登入（票的編號）用的那一台裝置：裝置憑證的 SHA-256；沒有這次登入、沒有憑證的是空的。';
