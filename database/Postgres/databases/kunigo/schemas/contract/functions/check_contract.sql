-- 合約範本的規則：名稱、檔案和裡面的欄位都對才放得上去
CREATE OR REPLACE FUNCTION contract.check_contract() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.name := btrim(NEW.name, E' \t\r\n');
    IF NEW.type = 'template' THEN
        PERFORM pg_advisory_xact_lock(hashtext('contract_name'));
        PERFORM public.refuse(
            CASE WHEN COALESCE(NEW.name, '') = '' THEN '要填名稱' END,
            CASE WHEN char_length(NEW.name) > 100 THEN '名稱最多 100 個字' END,
            contract.name_taken(NEW.id, NEW.name));
        RETURN NEW;
    ELSIF NEW.type = 'remove' THEN
        PERFORM public.refuse(CASE WHEN NOT EXISTS (SELECT 1 FROM contract.vw_contract t WHERE t.type = 'template' AND t.id = NEW.parent_id) THEN '這份範本已經不存在，重新整理後再看' END);
        RETURN NEW;
    END IF;
    PERFORM public.refuse(
        CASE WHEN NEW.content IS NULL OR lower(NEW.name) !~ '\.docx$' OR NEW.fields IS NULL THEN '要放 Word 檔（.docx）' END,
        CASE WHEN octet_length(NEW.content) > 5 * 1024 * 1024 THEN '檔案最大 5 MB' END);
    PERFORM public.refuse((SELECT s.wrong FROM contract.sort_fields(NEW.fields) AS s));
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION contract.check_contract() IS '寫進範本、範本的檔、刪除範本之前（觸發器 contract_check）：名稱沒填、太長、重複，檔案不是 Word 檔、太大，檔裡有不認得的欄位、沒成對的 {{ }}、每一項的欄位沒寫在表格裡，都擋下（錯誤訊息是給使用者看的字）。';
