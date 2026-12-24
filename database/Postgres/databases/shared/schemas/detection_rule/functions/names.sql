-- 規則用到的名稱：封鎖對象的每一種、每一封信，一次拿齊，寫規則的字時照它對
CREATE OR REPLACE FUNCTION detection_rule.names() RETURNS jsonb
    LANGUAGE sql STABLE
    AS $$
    SELECT jsonb_object_agg(c.kind || ' ' || c.code, c.name) FROM detection_rule.choices() AS c WHERE c.kind IN ('group', 'letter');
$$;

COMMENT ON FUNCTION detection_rule.names() IS '「<哪一種> <編號>」對到畫面上的名稱，例：「group ip」對到 IP、「letter account_login_warning」對到那一封信的名稱；交給 detection_rule.texts。';

GRANT EXECUTE ON FUNCTION detection_rule.names() TO kunigo, edgejob, mailjob;
