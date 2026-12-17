-- 要寄的信：本體在 mail 庫的 mail.mail；外洩次數變多時排一封提醒信
CREATE FOREIGN TABLE mail.mail (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    sender character varying(255),
    recipients text[],
    subject character varying(255),
    template_id character varying(100),
    template_variables jsonb
)
SERVER mail
OPTIONS (schema_name 'mail', table_name 'mail');

COMMENT ON FOREIGN TABLE mail.mail IS '本體在 mail 庫的 mail.mail；這裡只用來排外洩提醒信。';

GRANT SELECT, INSERT ON mail.mail TO kunigo;
