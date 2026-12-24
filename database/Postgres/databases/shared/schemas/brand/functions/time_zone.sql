-- 時區：讓畫面、信、紀錄上的時間照公司設定的時區寫
CREATE OR REPLACE FUNCTION brand.time_zone() RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT (b.time_zone)::text FROM brand.vw_brand AS b;
$$;

COMMENT ON FUNCTION brand.time_zone() IS '公司資料設定的時區，例：Asia/Taipei；在 view 裡寫成 (SELECT brand.time_zone())，一次查詢只讀一次。';
