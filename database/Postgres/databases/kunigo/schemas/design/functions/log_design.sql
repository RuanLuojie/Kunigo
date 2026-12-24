-- 樣品的紀錄：PM 替客戶記確認、停用或重新產生客戶的網址，在那一張單記一筆
CREATE OR REPLACE FUNCTION design.log_design() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    target record;
BEGIN
    SELECT r.request_no, r.subject INTO target FROM request.vw_request AS r WHERE r.id = NEW.request_id;
    PERFORM event_log.log_change('pm', target.request_no, target.subject, CASE WHEN NEW.type = 'link' THEN 'renew' ELSE NEW.type END, '[]'::jsonb);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION design.log_design() IS '公司的人自己寫進 agree、stop、link 時，在那一張單記一筆紀錄：客戶已確認、停用網址、重新產生網址。';
