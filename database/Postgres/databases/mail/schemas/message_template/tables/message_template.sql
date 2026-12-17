-- 信的範本和信裡的圖：一種信一列、一張圖一列；寄信時照代碼查出主旨、寄件人和內文
CREATE TABLE message_template.message_template (
    code character varying(40) NOT NULL,
    channel character varying(10) NOT NULL,
    title character varying(200),
    is_active boolean DEFAULT true NOT NULL,
    template_id character varying(100),
    sender character varying(255),
    html text,
    content bytea,
    content_type character varying(100),
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE message_template.message_template IS '信的範本和信裡的圖，一種信一列、一張圖一列；多一種信就是多一列。不管用 Resend 還是 SMTP 寄，信的內容都在這裡。';

COMMENT ON COLUMN message_template.message_template.code IS '哪一種信，例 account_welcome；[image] 圖的名字，內文用 cid:<code> 放它。';

COMMENT ON COLUMN message_template.message_template.channel IS 'email＝一種信；image＝信裡用的圖。';

COMMENT ON COLUMN message_template.message_template.title IS '[email] 信件主旨，{{名稱}} 換成信的變數。';

COMMENT ON COLUMN message_template.message_template.is_active IS '還用不用；停用的信不寄、圖不夾。';

COMMENT ON COLUMN message_template.message_template.template_id IS '[email] 以前在 Resend 後台的範本編號；舊的信寫的是這個編號，靠它對回這份範本。新的信寫 code。';

COMMENT ON COLUMN message_template.message_template.sender IS '[email] 寄件人，可寫成「名稱 <信箱>」；信自己沒寫寄件人時用它。';

COMMENT ON COLUMN message_template.message_template.created_at IS '建立的時刻。';

COMMENT ON COLUMN message_template.message_template.updated_at IS '最後一次改動的時刻。';

ALTER TABLE ONLY message_template.message_template
    ADD CONSTRAINT message_template_pkey PRIMARY KEY (code, channel);

CREATE TRIGGER message_template_keep_created_at BEFORE UPDATE ON message_template.message_template FOR EACH ROW EXECUTE FUNCTION mail.keep_created_at();

CREATE TRIGGER message_template_moddatetime BEFORE UPDATE ON message_template.message_template FOR EACH ROW EXECUTE FUNCTION mail.moddatetime('updated_at');

COMMENT ON COLUMN message_template.message_template.html IS '[email] 信的內文，變數寫成 {{{名稱}}}；圖寫成 cid:<圖的 code>，寄的時候夾在信裡。';

COMMENT ON COLUMN message_template.message_template.content IS '[image] 信裡用的圖本身；code 就是內文裡 cid: 後面那個名字。';

COMMENT ON COLUMN message_template.message_template.content_type IS '[image] 圖的格式（例：image/gif）。';

COMMENT ON COLUMN message_template.message_template.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE message_template.message_template ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON message_template.message_template USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE message_template.message_template TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA message_template TO kunigo;
