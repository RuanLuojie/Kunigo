-- 開新案件的紀錄：PM 替客戶開一張洽詢，在那一家客戶記一筆
CREATE OR REPLACE FUNCTION request.log_request() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    company record;
BEGIN
    SELECT c.id, c.name INTO company
      FROM customer.vw_customer AS p
      JOIN customer.vw_customer AS c ON c.id = COALESCE(p.parent_id, p.id)
     WHERE p.id = NEW.party_id;
    PERFORM event_log.log_change('customer', (company.id)::text, company.name, 'open',
        jsonb_build_array(jsonb_build_object('name', '案件', 'from', '', 'to', concat_ws(' ', NEW.request_no, NEW.subject))));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION request.log_request() IS '登入的人自己開一張洽詢時，在那一家客戶記一筆紀錄：開了哪一張（單號、主旨）。';
