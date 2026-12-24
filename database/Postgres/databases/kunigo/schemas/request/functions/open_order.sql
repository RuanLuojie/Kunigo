-- 成立訂單：客戶送出申請時，在案件後面接一張訂單，拿到訂單編號
CREATE OR REPLACE FUNCTION request.open_order(p_case integer) RETURNS integer
    LANGUAGE sql
    AS $$
    INSERT INTO request.request (type, parent_id, party_id, owner_no, subject)
    SELECT 'O', t.id, t.party_id, t.owner_no, t.subject FROM request.request AS t WHERE t.id = p_case AND t.type = 'T'
    RETURNING id;
$$;

COMMENT ON FUNCTION request.open_order(integer) IS '客戶送出申請時（quotation 的觸發器 quotation_order 呼叫）：照那一張案件開一張訂單（O），回訂單的 id；一個案件只有一張訂單。';
