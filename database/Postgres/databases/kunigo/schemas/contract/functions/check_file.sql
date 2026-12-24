-- 範本要有檔案：一份範本寫好時，一定有一個檔
CREATE OR REPLACE FUNCTION contract.check_file() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM public.refuse(CASE WHEN NOT EXISTS (SELECT 1 FROM contract.contract f WHERE f.type = 'file' AND f.parent_id = NEW.id) THEN '要放 Word 檔（.docx）' END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION contract.check_file() IS '一份範本連同它的檔都寫好時（觸發器 contract_check_file，交易結束前）：沒有檔就擋下，整份不寫。';
