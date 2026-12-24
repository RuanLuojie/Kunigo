-- 對話的內容：一則對話寫好時，要有字或檔案，檔案合計不超過上限；放樣品的那一則寫出放了什麼
CREATE OR REPLACE FUNCTION pm.check_said() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    talk bigint := CASE WHEN NEW.type = 'chat' THEN NEW.id ELSE COALESCE(NEW.parent_id, NEW.id) END;
    files record;
BEGIN
    SELECT count(*) AS amount, sum(octet_length(f.content)) AS size, string_agg(f.name, '、' ORDER BY f.id) FILTER (WHERE f.type = 'sample_put') AS put INTO files
      FROM pm.pm f WHERE f.type IN ('file', 'sample_put') AND talk IN (f.parent_id, f.id);
    PERFORM public.refuse(
        CASE WHEN COALESCE(NEW.body, '') = '' AND files.amount = 0 THEN '要寫字、貼網址或加檔案' END,
        public.files_fault(files.size));
    UPDATE pm.pm SET body = '放了樣品：' || files.put WHERE id = NEW.id AND type = 'chat' AND files.put IS NOT NULL;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION pm.check_said() IS '對話的一則連同它的檔都寫好時（觸發器 pm_check_said，交易結束前）：沒有字也沒有檔案、檔案和樣品的內容合計超過 20MB 就擋下，整則不寫；之後補一個檔、換檔的內容也照樣算合計；放了樣品的那一則，字寫成「放了樣品：」接每一個名稱。';
