-- 申請成立：客戶送出申請之後，案件成為訂單、產生合約，在案件的對話接一則
CREATE OR REPLACE FUNCTION quotation.order_sheet() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    made integer := request.open_order(NEW.request_id);
    sheet record;
BEGIN
    SELECT q.file_id, q.quote_no INTO sheet FROM quotation.vw_quotation q WHERE q.type = 'sheet' AND q.id = NEW.parent_id;
    PERFORM contract.make_contract(made, sheet.file_id, NEW.parent_id, NEW.answers);
    PERFORM pm.said_in_design(NEW.request_id, NULL,
        (SELECT COALESCE(NULLIF(c.contact, ''), c.customer)::character varying FROM pm.vw_pm c WHERE c.type = 'case' AND c.id = NEW.request_id::text),
        '照報價單 ' || sheet.quote_no || ' 送出申請，成立訂單 ' || (SELECT o.request_no FROM request.vw_request o WHERE o.id = made));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION quotation.order_sheet() IS 'quotation 新增一列客戶的申請（apply）之後（觸發器 quotation_order）：請 request 開訂單、contract 產生合約、pm 在跟開發的對話接一則。';
