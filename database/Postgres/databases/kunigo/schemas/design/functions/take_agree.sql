-- 收回客戶的確認：案件退回到客戶確認之前時，確認過的不算，客戶可以重新確認
CREATE OR REPLACE FUNCTION design.take_agree(p_request integer, p_actor character varying) RETURNS void LANGUAGE sql AS $$
    INSERT INTO design.design (type, request_id, actor_no)
    SELECT 'cancel', p_request, p_actor
     WHERE EXISTS (SELECT 1 FROM design.vw_design b WHERE b.type = 'book' AND b.case_id = p_request AND b.version IS NOT NULL);
$$;

COMMENT ON FUNCTION design.take_agree(integer, character varying) IS '案件退回到客戶確認之前（pm 的觸發器 pm_turn_agree 呼叫）：客戶有確認過就記一次取消確認。';
