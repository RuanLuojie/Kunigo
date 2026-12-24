-- 新國家：這個人從沒從這個國家登入過，讓偵測規則決定要不要寄安全信
CREATE OR REPLACE FUNCTION access_key.is_new_country(who text, country text, ticket text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT is_new_country.country IS NOT NULL AND count(*) > 0 AND NOT COALESCE(bool_or(a.country = is_new_country.country), false)
      FROM access_key.approval_of(is_new_country.who) AS a
     WHERE a.counts AND a.target_code <> is_new_country.ticket;
$$;

COMMENT ON FUNCTION access_key.is_new_country(text, text, text) IS '人員 who（AD）別的裝置加入時都不在這個國家；ticket 是正在看的這一張票，不拿自己比；第一台裝置沒東西可比，不算新；查不到國家的不算新。';
