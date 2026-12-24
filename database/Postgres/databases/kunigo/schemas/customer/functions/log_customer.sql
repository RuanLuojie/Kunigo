-- 客戶的紀錄：PM 註冊、修改一個客戶和它的聯絡人，記一筆
CREATE OR REPLACE FUNCTION customer.log_customer() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    company record;
BEGIN
    IF NEW.type = 'company' THEN
        PERFORM event_log.log_change('customer', (NEW.id)::text, NEW.name, CASE WHEN TG_OP = 'INSERT' THEN 'create' ELSE 'update' END, jsonb_build_array(
            jsonb_build_object('name', '名稱', 'from', COALESCE(OLD.name, ''), 'to', COALESCE(NEW.name, '')),
            jsonb_build_object('name', '來源', 'from', COALESCE(OLD.source, ''), 'to', COALESCE(NEW.source, '')),
            jsonb_build_object('name', '想做的項目', 'from', COALESCE(OLD.want, ''), 'to', COALESCE(NEW.want, '')),
            jsonb_build_object('name', '預算', 'from', COALESCE(OLD.budget, ''), 'to', COALESCE(NEW.budget, '')),
            jsonb_build_object('name', '平台案件編號', 'from', COALESCE(OLD.platform_no, ''), 'to', COALESCE(NEW.platform_no, '')),
            jsonb_build_object('name', '備註', 'from', COALESCE(OLD.note, ''), 'to', COALESCE(NEW.note, ''))));
    ELSE
        SELECT c.id, c.name INTO company FROM customer.customer AS c WHERE c.id = NEW.parent_id;
        PERFORM event_log.log_change('customer', (company.id)::text, company.name, 'update', jsonb_build_array(
            jsonb_build_object('name', '聯絡人', 'from', COALESCE(OLD.name, ''), 'to', COALESCE(NEW.name, '')),
            jsonb_build_object('name', '電話', 'from', COALESCE(OLD.phone, ''), 'to', COALESCE(NEW.phone, '')),
            jsonb_build_object('name', '信箱', 'from', COALESCE(OLD.email, ''), 'to', COALESCE(NEW.email, ''))));
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION customer.log_customer() IS '登入的人自己新增、修改一家客戶或它的聯絡人時記一筆紀錄，記在那一家客戶上：名稱、來源、想做的項目、預算、平台案件編號、備註、聯絡人、電話、信箱各從什麼改成什麼。';
