-- 排一封信：讓別的主題排一封系統信，寄信程式照順序寄
CREATE OR REPLACE FUNCTION mail.queue(address text, template text, variables jsonb, secret jsonb DEFAULT NULL, title text DEFAULT NULL, body text DEFAULT NULL) RETURNS uuid
    LANGUAGE sql
    AS $$
    INSERT INTO mail.mail (recipients, template_id, template_variables, secret_plain, subject, html)
    VALUES (ARRAY[address], template, variables, secret::text, title, body)
    RETURNING id;
$$;

COMMENT ON FUNCTION mail.queue(text, text, jsonb, jsonb, text, text) IS '排一封系統信給 address：template 是信件範本的代碼，不照範本時自己給主旨 title 和內容 body；variables 是要套的值，secret 是不能明文存的值（鎖起來才存）；回傳那封信的 id。';
