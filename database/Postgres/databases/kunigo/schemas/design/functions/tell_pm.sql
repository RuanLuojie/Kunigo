-- 告訴開發：客戶在樣品確認留言、回覆、確認、取消確認時，在跟開發的對話接一則
CREATE OR REPLACE FUNCTION design.tell_pm() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pm.said_in_design(NEW.request_id, NEW.id, NEW.name,
        CASE NEW.type
            WHEN 'note' THEN '在樣品第 ' || COALESCE(NEW.version::text, '') || ' 版留言'
                             || COALESCE('（' || NULLIF(concat_ws('，', NULLIF(NEW.page_name, ''), NULLIF(NEW.screen, '')), '') || '）', '') || '：'
            WHEN 'reply' THEN '在樣品回覆留言 ' || COALESCE((SELECT n.no::text FROM design.vw_design n WHERE n.type = 'note' AND n.id = NEW.parent_id::text AND NOT n.gone), '') || '：'
            WHEN 'agree' THEN '確認了樣品第 ' || COALESCE(NEW.version::text, '') || ' 版'
            ELSE '取消確認樣品'
        END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION design.tell_pm() IS 'design 新增客戶寫的留言、回覆、確認、取消確認之後（觸發器 design_tell_pm）：請 pm 在跟開發的對話接一則，寫在哪一版、哪裡（留言）、回覆第幾則，或確認了第幾版、取消確認。';
