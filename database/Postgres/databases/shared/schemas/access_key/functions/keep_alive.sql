-- 還有人在用：這台裝置有人按、打字時記下時刻，閒置的時間從這一刻重新算
CREATE OR REPLACE FUNCTION access_key.keep_alive() RETURNS void
    LANGUAGE sql
    AS $$
    UPDATE access_key.access_key AS k SET used_at = now()
     WHERE (k.type)::text = 'login' AND (k.code)::text IN (SELECT (v.code)::text FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'signed');
$$;

COMMENT ON FUNCTION access_key.keep_alive() IS '把這台裝置拿著、還算數的那張票（連線設定 app.ticket、app.ip）的 used_at 換成現在；已經登出、閒置過久的不換。';

GRANT EXECUTE ON FUNCTION access_key.keep_alive() TO kunigo;
