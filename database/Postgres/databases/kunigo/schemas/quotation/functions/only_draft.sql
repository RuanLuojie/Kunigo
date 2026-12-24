-- 只能刪還沒給的：給過客戶的報價單、申請都留著
CREATE OR REPLACE FUNCTION quotation.only_draft() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM public.refuse(CASE WHEN OLD.type <> 'sheet' OR EXISTS (SELECT 1 FROM quotation.quotation g WHERE g.type = 'give' AND g.parent_id = OLD.id) THEN '已經給了客戶的報價單不能刪' END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION quotation.only_draft() IS '刪 quotation 的一列之前（觸發器 quotation_only_draft；案件整張刪掉時不管）：只有還沒給客戶的報價單可以刪。';
