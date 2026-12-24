-- 看過對話：一個人看過一張單的對話時，記下他看到哪一則
CREATE OR REPLACE FUNCTION pm.mark_seen() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.parent_id := (SELECT max(c.id) FROM pm.pm c WHERE c.request_id = NEW.request_id AND c.type = 'chat');
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION pm.mark_seen() IS 'pm 寫進一列 seen 之前（觸發器 pm_mark_seen）：把 parent_id 填成這張單現在最後一則對話，之後才來的對話對這個人算沒看過。';
