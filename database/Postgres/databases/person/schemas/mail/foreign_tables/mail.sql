-- 要寄的信：本體在 mail 庫的 mail.mail；辦好、換新密碼、停用、刪除時排一封信。密碼放 secret_plain，寫進去的那一刻由 mail 庫鎖住
CREATE FOREIGN TABLE mail.mail (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    recipients text[],
    template_id character varying(100),
    template_variables jsonb,
    secret_plain text
)
SERVER mail
OPTIONS (schema_name 'mail', table_name 'mail');

COMMENT ON FOREIGN TABLE mail.mail IS '本體在 mail 庫的 mail.mail；這裡只用來排歡迎信、換新密碼的信、停用和刪除通知信。';

GRANT SELECT, INSERT ON mail.mail TO kunigo;
