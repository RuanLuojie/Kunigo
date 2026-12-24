-- 這台裝置打開過保險箱沒有：讓第一次打開的裝置分得出來
CREATE OR REPLACE FUNCTION access_key.has_opened(who text, ticket text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM event_log.event_log AS e
                     JOIN access_key.access_key AS d ON (d.type)::text = 'login' AND (d.code)::text = (e.device)::text
                    WHERE (e.type)::text IN ('vault_open', 'vault_new') AND (e.employee_no)::text = has_opened.who
                      AND ((d.code)::text = has_opened.ticket OR d.device_hash = access_key.device_of(has_opened.ticket)));
$$;

COMMENT ON FUNCTION access_key.has_opened(text, text) IS '人員 who（AD）以前在這一台裝置（ticket 那一次登入用的）打開過或建立過保險箱。';
