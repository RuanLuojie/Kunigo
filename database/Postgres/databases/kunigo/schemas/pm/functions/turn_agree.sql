-- 退回時的確認：退回到客戶確認之前就收回確認，復原就放回來，案件和樣品確認才對得上
CREATE OR REPLACE FUNCTION pm.turn_agree() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    line pm.pm := CASE WHEN TG_OP = 'INSERT' THEN NEW ELSE OLD END;
BEGIN
    IF EXISTS (SELECT 1 FROM pm.pm AS s JOIN pm.pm AS g ON g.type = 'stage' AND g.rule ->> 'when' = 'agree' WHERE s.type = 'stage' AND s.body = line.body AND s.size >= g.size) THEN
        RETURN NULL;
    END IF;
    IF TG_OP = 'INSERT' THEN
        PERFORM design.take_agree(NEW.request_id, NEW.actor_no);
    ELSE
        PERFORM design.keep_agree(OLD.request_id, OLD.created_at);
    END IF;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION pm.turn_agree() IS 'pm 新增、刪掉一列退回（back）之後（觸發器 pm_turn_agree、pm_turn_agree_undone）：退回到「客戶確認了」那個階段之前的，請 design 收回、放回客戶的確認。';
