-- 閒置的界線：最後一次操作早於這個時刻的裝置就算登出
CREATE OR REPLACE FUNCTION access_key.idle_since() RETURNS timestamp with time zone
    LANGUAGE sql STABLE
    AS $$
    SELECT now() - make_interval(mins => b.idle_minutes) FROM brand.vw_brand AS b;
$$;

COMMENT ON FUNCTION access_key.idle_since() IS '閒置的界線：現在往前推公司資料設定的閒置分鐘數；access_key 的 used_at 早於它的登入就算登出。';
