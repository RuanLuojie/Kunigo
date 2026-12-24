-- 案件、客戶的紀錄：PM 給樣品、追進度、退回、取消、刪除客戶，和把它們復原，各記一筆
CREATE OR REPLACE FUNCTION pm.log_pm() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    line record;
    target record;
BEGIN
    IF TG_OP = 'DELETE' THEN
        line := OLD;
    ELSE
        line := NEW;
    END IF;

    IF line.type = 'remove' THEN
        SELECT c.id, c.name INTO target FROM customer.vw_customer AS c WHERE c.id = line.customer_id;
        PERFORM event_log.log_change('customer', (target.id)::text, target.name, CASE WHEN TG_OP = 'DELETE' THEN 'restore' ELSE 'delete' END, '[]'::jsonb);
    ELSE
        SELECT r.request_no, r.subject INTO target FROM request.vw_request AS r WHERE r.id = line.request_id;
        PERFORM event_log.log_change('pm', target.request_no, target.subject,
            CASE WHEN TG_OP = 'DELETE' THEN 'restore' WHEN line.type = 'resume' THEN 'back' ELSE line.type END, '[]'::jsonb);
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION pm.log_pm() IS '登入的人自己寫進或刪掉一列時記一筆紀錄：remove 記在那一家客戶（刪除；刪掉這一列是復原）；sample、chase、back、resume、cancel 記在那一張單（給客戶、追進度、退回、取消；刪掉這一列是復原）。';
