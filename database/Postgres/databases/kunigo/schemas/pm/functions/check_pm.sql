-- 案件的規則：每一個動作在哪個階段才能做，做得成的補齊這一列
CREATE OR REPLACE FUNCTION pm.check_pm() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    held record;
    buyer record;
BEGIN
    IF NEW.type = 'remove' THEN
        SELECT c.case_id INTO buyer FROM pm.vw_pm c WHERE c.type = 'customer' AND c.id = NEW.customer_id::text;
        PERFORM public.refuse(
            CASE WHEN NOT FOUND THEN '這個客戶已經不存在，重新整理後再看' END,
            CASE WHEN buyer.case_id IS NOT NULL THEN '這個客戶有案件，不能刪除' END);
        RETURN NEW;
    END IF;

    SELECT c.customer_id, c.stage, c.back_to, c.plan INTO held FROM pm.vw_pm c WHERE c.type = 'case' AND c.id = NEW.request_id::text;
    PERFORM public.refuse(CASE WHEN NOT FOUND THEN '這個案件已經不存在，重新整理後再看' END);
    NEW.customer_id := held.customer_id;
    NEW.body := btrim(NEW.body, E' \t\r\n');

    PERFORM public.refuse(
        CASE WHEN NEW.type = 'back' AND held.back_to IS NULL THEN (SELECT string_agg(s.name, '、' ORDER BY s.size) FROM pm.pm s WHERE s.type = 'stage' AND s.rule ->> 'back' IS NULL) || '的案件不能退回上一階段'
             WHEN NEW.type = 'cancel' AND held.stage = 'cancelled' THEN '這張單已經取消了'
             WHEN NEW.type = 'back' AND held.stage = 'cancelled' THEN pm.open_case(held.customer_id, NEW.request_id)
             WHEN NEW.type IN ('sample', 'chase', 'cancel') THEN pm.stage_fault(held.stage, NEW.type) END,
        CASE WHEN NEW.type = 'chat' AND char_length(NEW.body) > 2000 THEN '最多 2000 個字' END,
        CASE WHEN NEW.type = 'ask' AND NOT held.plan THEN '先放 PLAN，才能問' END,
        CASE WHEN NEW.type = 'ask' AND COALESCE(NEW.body, '') = '' THEN '要填客戶問題' END,
        CASE WHEN NEW.type = 'ask' AND char_length(NEW.body) > 200 THEN '最多 200 個字' END,
        CASE WHEN NEW.type = 'sample_put' AND NEW.content IS NULL AND COALESCE(NEW.body, '') !~* '^https?://[^\s/?#]+' THEN '網址要寫整個，例：https://demo.example.com' END);

    NEW.body := CASE NEW.type WHEN 'chase' THEN '客戶在問進度，現在做到哪裡？' WHEN 'back' THEN NULLIF(held.back_to, '') ELSE NEW.body END;
    NEW.type := CASE WHEN NEW.type = 'chase' THEN 'chat' WHEN NEW.type = 'back' AND held.stage = 'cancelled' THEN 'resume' ELSE NEW.type END;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION pm.check_pm() IS '案件寫進一列之前（觸發器 pm_check）：階段不對、內容不對的擋下（錯誤訊息是給使用者看的字）；做得成的補齊：客戶照案件填；追進度（chase）寫成對話的一則；退回（back）填退回哪一個階段，已取消的寫成 resume。';
