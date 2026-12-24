-- 給樣品：PM 給了客戶樣品時，讓客戶有打得開的網址
CREATE OR REPLACE FUNCTION pm.give_sample() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM design.give_link(NEW.request_id, NEW.actor_no);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION pm.give_sample() IS 'pm 新增一列樣品給了客戶（sample）之後（觸發器 pm_give_sample）：這個案件還沒有客戶打得開的網址就請 design 產生一個。';
