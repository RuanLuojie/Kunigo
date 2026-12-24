-- 留言的內容：一則留言、回覆寫好時，要有字或檔案，檔案合計不超過上限
CREATE OR REPLACE FUNCTION design.check_said() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    note bigint := CASE WHEN NEW.type = 'file' THEN COALESCE(NEW.parent_id, NEW.id) ELSE NEW.id END;
    files record;
BEGIN
    SELECT count(*) AS amount, sum(octet_length(f.content)) AS size INTO files FROM design.design f WHERE f.type = 'file' AND note IN (f.parent_id, f.id);
    PERFORM public.refuse(
        CASE WHEN COALESCE(NEW.body, '') = '' AND files.amount = 0 THEN '要寫字或加檔案' END,
        public.files_fault(files.size));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION design.check_said() IS '一則留言、回覆連同它的檔都寫好時（觸發器 design_check_said，交易結束前）：沒有字也沒有檔案、檔案合計超過 20MB 就擋下，整則不寫；之後補一個檔、換檔的內容也照樣算合計。';
