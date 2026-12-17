-- 要寄的信：本體在 mail 的 mail.mail。逐欄寫出，建立時不必連到對方。
CREATE FOREIGN TABLE mail.mail (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    sender character varying(255),
    recipients text[],
    bcc text[],
    reply_to text[],
    subject character varying(255),
    html text,
    template_id character varying(100),
    template_variables jsonb,
    attachments jsonb,
    headers jsonb,
    status_code integer,
    response jsonb,
    secret bytea,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
)
SERVER mail
OPTIONS (
    schema_name 'mail',
    table_name 'mail'
);



COMMENT ON FOREIGN TABLE mail.mail IS '要寄的信，本體在 mail，這裡只是指標；偵測規則中了要寄的安全信由 event_log.judge_event 寫進這裡，欄位的意思見 mail 的 mail.mail。';

GRANT SELECT, INSERT, UPDATE ON mail.mail TO kunigo;
