-- 刪除的規則：人員只能刪還沒寄出的草稿和它的附件、資料夾、規則、簽名，信和對信做過的事都留著
CREATE OR REPLACE FUNCTION mail.check_drop() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM public.refuse(
        CASE WHEN OLD.type NOT IN ('draft', 'file', 'folder', 'rule', 'signature') THEN '這一筆不能刪' END,
        CASE WHEN OLD.type IN ('draft', 'file') AND EXISTS (SELECT 1 FROM mail.mail AS s WHERE s.type = 'mail' AND s.mail_id = CASE OLD.type WHEN 'draft' THEN OLD.id ELSE OLD.mail_id END) THEN '已經寄出了，不能刪' END,
        CASE WHEN OLD.type = 'file' AND EXISTS (SELECT 1 FROM mail.mail AS m WHERE m.type = 'received' AND m.id = OLD.mail_id) THEN '收到的信的附件不能刪' END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION mail.check_drop() IS '刪 mail 的一列之前（觸發器 mail_check_drop；跟著草稿、資料夾一起刪的不經過）：draft、folder、rule、signature 和還沒寄出的草稿的 file 可以刪，其他的擋下。';
