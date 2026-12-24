-- 樣品確認的規則：客戶、公司的人做的每一件事能不能做，做得成的補齊這一列
CREATE OR REPLACE FUNCTION design.check_design() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    us boolean := NEW.actor_no IS NOT NULL;
    held record;
    book record;
    target record;
    mine boolean;
BEGIN
    SELECT c.version, c.given, c.stage, c.before_quote, COALESCE(NULLIF(c.contact, ''), c.customer) AS asker INTO held FROM pm.vw_pm c WHERE c.type = 'case' AND c.id = NEW.request_id::text;
    PERFORM public.refuse(CASE WHEN NOT FOUND THEN '這個網址不能用了，請跟給你網址的人要新的' END);

    NEW.key := CASE WHEN NEW.type IN ('link', 'pass', 'open') THEN NEW.key END;
    NEW.body := btrim(NEW.body, E' \t\r\n');
    NEW.name := btrim(NEW.name);

    IF NEW.type IN ('note', 'reply', 'edit', 'drop', 'back', 'done', 'undone') THEN
        NEW.guest := CASE WHEN NOT us THEN NULLIF(NEW.guest, '') END;
        NEW.name := CASE WHEN NOT us THEN NEW.name END;
        SELECT d.type, d.note_id, d.gone, d.author INTO target FROM design.vw_design d WHERE d.type IN ('note', 'reply') AND d.case_id = NEW.request_id AND d.id = NEW.parent_id::text;
        mine := COALESCE(target.author = COALESCE(NEW.actor_no, NEW.guest), false);
    END IF;

    IF NEW.type IN ('note', 'reply', 'edit') THEN
        PERFORM public.refuse(
            CASE WHEN NOT us AND COALESCE(NEW.name, '') = '' THEN '要填名字' END,
            CASE WHEN char_length(NEW.name) > 30 THEN '名字最多 30 個字' END,
            CASE WHEN NEW.type = 'edit' AND COALESCE(NEW.body, '') = '' THEN '要寫字或加檔案' END,
            CASE WHEN char_length(NEW.body) > 2000 THEN '最多 2000 個字' END,
            CASE WHEN NEW.type = 'note' AND NOT EXISTS (SELECT 1 FROM pm.vw_pm v WHERE v.type = CASE WHEN us THEN 'version' ELSE 'given' END AND v.case_id = NEW.request_id AND v.version = NEW.version) THEN '找不到這一版樣品，重新整理後再寫' END,
            CASE WHEN NEW.type <> 'note' AND target.gone IS NOT FALSE THEN '這一則已經刪除' END,
            CASE WHEN NEW.type = 'edit' AND target.gone IS FALSE AND NOT mine THEN '只能修改自己寫的' END);
        NEW.parent_id := CASE WHEN NEW.type = 'reply' THEN target.note_id::bigint ELSE NEW.parent_id END;
    ELSIF NEW.type IN ('drop', 'back') THEN
        PERFORM public.refuse(
            CASE WHEN target.type IS NULL THEN '找不到這一則' END,
            CASE WHEN target.type IS NOT NULL AND NOT mine THEN '只能刪除自己寫的' END);
    ELSIF NEW.type IN ('done', 'undone') THEN
        PERFORM public.refuse(CASE WHEN NOT us OR target.type IS DISTINCT FROM 'note' OR target.gone THEN '找不到這一則' END);
        SELECT max(v.version) INTO NEW.version FROM pm.vw_pm v WHERE v.type = 'version' AND v.case_id = NEW.request_id;
    ELSIF NEW.type IN ('agree', 'cancel') THEN
        SELECT b.version, b.who INTO book FROM design.vw_design b WHERE b.type = 'book' AND b.case_id = NEW.request_id;
        NEW.version := CASE WHEN NEW.type = 'cancel' THEN book.version WHEN us THEN held.version ELSE NEW.version END;
        NEW.name := CASE WHEN NEW.type = 'cancel' THEN book.who WHEN us THEN held.asker ELSE NEW.name END;
        PERFORM public.refuse(
            CASE WHEN NOT held.given THEN '樣品還沒給客戶' END,
            CASE WHEN us AND pg_trigger_depth() = 1 THEN pm.stage_fault(held.stage, 'agree') END,
            CASE WHEN NOT us AND held.given AND NOT held.before_quote THEN '已經報價了，要改請跟給你網址的人說' END,
            CASE WHEN NEW.type = 'agree' AND COALESCE(NEW.name, '') = '' THEN '要填名字' END,
            CASE WHEN NEW.type = 'agree' AND NOT us AND char_length(NEW.name) > 30 THEN '名字最多 30 個字' END,
            CASE WHEN NEW.type = 'agree' AND NEW.version IS DISTINCT FROM held.version THEN '剛剛給了新的一版，看過再確認' END,
            CASE WHEN NEW.type = 'cancel' AND book.version IS NULL THEN '還沒有確認過' END);
    ELSIF NEW.type IN ('link', 'stop') THEN
        PERFORM public.refuse(CASE WHEN NOT held.given THEN '樣品還沒給客戶，還沒有網址' END);
    ELSIF NEW.type = 'pass' THEN
        SELECT u.employee_no INTO NEW.actor_no FROM principal.vw_principal u WHERE u.type = 'user' AND u.id = NEW.account_id;
        PERFORM public.refuse(CASE WHEN NEW.actor_no IS NULL OR NOT EXISTS (SELECT 1 FROM access_key.vw_access_key a WHERE a.type = 'entry' AND a.account_id = NEW.account_id AND a.code = 'Pm/Index' AND a.active) THEN '看不到案件那一頁的人不能打開' END);
    ELSIF NEW.type = 'open' THEN
        PERFORM public.refuse(CASE WHEN NOT EXISTS (SELECT 1 FROM design.vw_design s WHERE s.type = 'seat' AND s.case_id = NEW.request_id AND s.actor_no IS NOT DISTINCT FROM NEW.actor_no) THEN '這個網址不能用了，請跟給你網址的人要新的' END);
    ELSIF NEW.type = 'see' THEN
        PERFORM public.refuse(CASE WHEN us THEN '公司的人看過不算客戶看過' END);
    END IF;

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION design.check_design() IS '樣品確認寫進一列之前（觸發器 design_check）：不能做的擋下（錯誤訊息是給使用者看的字）；做得成的補齊：代號只留給網址、人員打開時拿到的和拿樣品的檔用的，公司的人不記名字和瀏覽器，回覆掛在那一則留言，標為已修改的記最新那一版，取消確認記原本確認的那一版和誰（案件退回時收回的也是）。';
