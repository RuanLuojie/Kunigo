-- 登入並加入這台裝置：設好密碼、第一次使用時，記下這次登入，過了就核准這台裝置
CREATE OR REPLACE FUNCTION access_key.join_device(person text, account text, login jsonb, key text) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO access_key.access_key (type, code, owner_no, email, secret_hash, device_hash, ip_address, user_agent, country, ua_brands, ua_full_version,
                                       platform, platform_version, mobile, model, arch, bitness, city, region, region_code, postal_code, metro_code, continent,
                                       latitude, longitude, timezone)
    SELECT 'login', r.code, person, account, r.secret_hash, r.device_hash, r.ip_address, r.user_agent, r.country, r.ua_brands, r.ua_full_version,
           r.platform, r.platform_version, r.mobile, r.model, r.arch, r.bitness, r.city, r.region, r.region_code, r.postal_code, r.metro_code, r.continent,
           r.latitude, r.longitude, r.timezone
      FROM jsonb_populate_record(NULL::access_key.access_key, login) AS r;

    INSERT INTO access_key.access_key (type, owner_no, target_code, approved_by)
    SELECT 'approve', v.employee_no, v.code, key
      FROM access_key.vw_access_key AS v
     WHERE (v.type)::text = 'ticket' AND (v.code)::text = login->>'code' AND (v.answer)::text = 'passed';
END;
$$;

COMMENT ON FUNCTION access_key.join_device(text, text, jsonb, text) IS '記下一次登入，登入過了就核准這台裝置：person 是他的 AD，account 是他的公司信箱，login 是站台整理好的那一筆登入（欄名同 access_key，secret_hash、device_hash 寫成 \x 開頭的十六進位），key 是核准用的設定連結權杖或加入碼的雜湊。';

GRANT EXECUTE ON FUNCTION access_key.join_device(text, text, jsonb, text) TO kunigo;
