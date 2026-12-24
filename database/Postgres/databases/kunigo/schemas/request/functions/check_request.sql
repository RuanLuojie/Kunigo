-- 開案件的規則：一個客戶同時只有一張還沒變成訂單的案件；主旨照客戶想做的項目
CREATE OR REPLACE FUNCTION request.check_request() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    buyer record;
BEGIN
    SELECT c.id, c.want INTO buyer FROM pm.vw_pm c WHERE c.type = 'customer' AND c.party_id = NEW.party_id;
    PERFORM public.refuse(
        CASE WHEN NOT FOUND THEN '這個客戶已經不存在，重新整理後再看' END,
        pm.open_case(buyer.id::integer));
    NEW.subject := buyer.want;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION request.check_request() IS '開一張案件之前（觸發器 request_check，只管 T）：客戶已經刪掉、還有沒變成訂單的案件就擋下；主旨填客戶想做的項目。';
