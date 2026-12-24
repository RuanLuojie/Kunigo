-- 登入過的裝置：打錯密碼、鎖住、直接進站台都看這台裝置認不認得
CREATE OR REPLACE FUNCTION access_key.is_known(who text, ip inet, device bytea, before_id integer DEFAULT NULL) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (
        SELECT 1 FROM access_key.approval_of(is_known.who) AS a
         WHERE a.counts AND a.network = ip_range.network_of(is_known.ip) AND a.device_hash = is_known.device AND a.id < COALESCE(is_known.before_id, 2147483647)
           AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS r
                             JOIN access_key.access_key AS d ON (d.type)::text = 'login' AND (d.code)::text = (r.target_code)::text
                            WHERE (r.type)::text = 'revoke' AND (r.revoked_by)::text IN ('revoke', 'refuse') AND (r.owner_no)::text = is_known.who AND r.id > a.id AND r.id < COALESCE(is_known.before_id, 2147483647)
                              AND d.device_hash = a.device_hash)
           AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS g
                            WHERE (g.type)::text = 'logout_all' AND (g.owner_no)::text = is_known.who AND g.id > a.id AND g.id < COALESCE(is_known.before_id, 2147483647)));
$$;

COMMENT ON FUNCTION access_key.is_known(text, inet, bytea, integer) IS '人員 who（AD）在這個網段核准過這一台裝置（device 是裝置憑證的 SHA-256），之後沒有撤銷、沒有登出所有裝置；沒有憑證的都不認得；before_id 是只看 access_key 的這個編號之前，不給是看到現在。';
