-- 給客戶網址：樣品給了客戶時，還沒有打得開的網址就產生一個，讓客戶打開樣品
CREATE OR REPLACE FUNCTION design.give_link(p_request integer, p_actor character varying) RETURNS void LANGUAGE sql AS $$
    INSERT INTO design.design (type, request_id, actor_no)
    SELECT 'link', p_request, p_actor
     WHERE NOT EXISTS (SELECT 1 FROM design.vw_design b WHERE b.type = 'book' AND b.case_id = p_request AND b.key IS NOT NULL);
$$;

COMMENT ON FUNCTION design.give_link(integer, character varying) IS '樣品給了客戶（pm 的觸發器 pm_give_sample 呼叫）：這個案件還沒有客戶打得開的網址就產生一個。';
