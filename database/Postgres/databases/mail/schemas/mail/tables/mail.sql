CREATE TABLE mail.mail (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    type character varying(20) DEFAULT 'mail' NOT NULL,
    mail_id uuid,
    attempt integer,
    sender_id integer,
    expires_at timestamp with time zone,
    outcome character varying(20),
    sender character varying(255),
    recipients text[],
    cc text[],
    bcc text[],
    reply_to text[],
    subject character varying(255),
    html text,
    text text,
    template_id character varying(100),
    template_variables jsonb,
    attachments jsonb,
    headers jsonb,
    status_code integer,
    response jsonb,
    secret bytea,
    secret_plain text,
    box character varying(40),
    size integer,
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE mail.mail IS '要寄的信、寄的過程、收到的信，和每個人在 WebMail 對信做的事，以 type 分辨：mail 一封要寄的信；start Worker 要用一個寄件服務寄這封信之前記的一筆；result 寄完記的結果；retry 管理員要這封信重寄；received 寄到人員公司信箱的一封信；read、unread 收信的人看過、標成未讀取；move 把一封信搬到一個信件匣；flag、unflag 加上、拿掉旗標；tag、untag 加上、拿掉一種分類；draft 一份草稿；file 一個附件；folder 一個自己開的資料夾；signature 一個人的簽名；rule 一條收信規則。draft、folder、signature、rule 會改、會刪，file 會刪，其他的只新增不改。這封信現在排著、寄出、被拒還是不確定，收到的信看過了沒、在哪一個信件匣，由 vw_mail 從這些列算。信進收件匣時（收到、從垃圾郵件搬回收件匣），觸發器照那個人的規則寫 move、read、flag、tag。人員在 WebMail 寫的內文（信、草稿、簽名）存在 html（有格式、圖是 data: 網址），純文字版 text 由觸發器照 html 算。';

COMMENT ON COLUMN mail.mail.type IS 'mail＝一封要寄的信（account_id 是空的是 Kunigo 排進來的，有值是那個人在 WebMail 寄的）；start＝開始用一個寄件服務寄；result＝寄的結果；retry＝管理員要重寄（之前被拒、不確定的都重新算）；received＝寄到人員公司信箱的一封信；read＝收信的人看過一封收到的信，或把它標成已讀取；unread＝收信的人把它標成未讀取；move＝把一封信搬到一個信件匣；flag、unflag＝加上、拿掉旗標；tag、untag＝加上、拿掉一種分類；draft＝一份草稿；file＝一個附件；folder＝一個自己開的資料夾；signature＝一個人寫信時帶的簽名（一個人一列）；rule＝一條收信規則（信進收件匣時符合條件就做動作）。';

COMMENT ON COLUMN mail.mail.mail_id IS '[start][result][retry] 是哪一封信（type 是 mail 那一列的 id）；[read][unread][move][flag][unflag][tag][untag] 是哪一封信；[mail] 從哪一份草稿寄出的（它的附件掛在那一份草稿下）；[draft] 回覆、轉寄的是哪一封信，新寫的是空的；[file] 掛在哪一份草稿、哪一封收到的信下；[folder] 子資料夾的上一層資料夾，最上層的是空的。';

COMMENT ON COLUMN mail.mail.attempt IS '[start][result] 這封信第幾次寄，從 1 開始；同一封信同一次只能有一列 start、一列 result。';

COMMENT ON COLUMN mail.mail.sender_id IS '[start][result] 用哪一個寄件服務（sender.sender 的 id）。';

COMMENT ON COLUMN mail.mail.expires_at IS '[start] 這一次的時限；過了還沒有 result 就算不確定寄出了沒，不自動重寄。比 Worker 等寄件服務的上限長。';

COMMENT ON COLUMN mail.mail.outcome IS '[result] sent＝寄件服務收下了；rejected＝寄件服務回了錯，確定沒寄出（原因在 response）。[tag][untag] 哪一種分類：red、orange、yellow、green、blue、purple。';

COMMENT ON COLUMN mail.mail.secret_plain IS '寫入時放不能明文存的範本變數（JSON，例：{"password": …}）；寫進來的那一刻由觸發器用 mail 庫的鑰匙加密成 secret、這一欄清空，表裡永遠是空的。';

COMMENT ON COLUMN mail.mail.id IS '這一筆的識別碼。';

COMMENT ON COLUMN mail.mail.sender IS '寄件人（Resend 的 from），可寫成「名稱 <信箱>」；網域要先在 Resend 驗證過。人員在 WebMail 寄的信是他的公司信箱；[received] 寄這封信來的信箱。';

COMMENT ON COLUMN mail.mail.recipients IS '收件人（Resend 的 to）；一封最多 50 個；[received] 這封信寫的收件人。';


COMMENT ON COLUMN mail.mail.cc IS '副本（Resend 的 cc）；[received] 這封信寫的副本。';

COMMENT ON COLUMN mail.mail.bcc IS '密件副本（Resend 的 bcc）。';

COMMENT ON COLUMN mail.mail.reply_to IS '回信寄到哪裡（Resend 的 reply_to）；[received] 這封信寫的回覆信箱（只有信箱，不帶名稱），沒寫是空的。';

COMMENT ON COLUMN mail.mail.subject IS '主旨（Resend 的 subject）；[received] 這封信的主旨；[draft] 草稿的主旨；[file] 檔名；[folder] 資料夾的名稱。';

COMMENT ON COLUMN mail.mail.html IS '內文（Resend 的 html）；純文字版由 Resend 從它產生。用範本寄的信是空的。[mail] 人員在 WebMail 寫的信：編輯框裡的內文，回覆、轉寄的接著原信那一段，圖是 data: 網址，寄的時候 vw_mail 換成夾在信裡的圖；以前只有純文字的是空的。[received] 這封信的 html 版，信裡的圖是 data: 網址；只有純文字版的是空的。[draft] 草稿編輯框裡的內文。[signature] 簽名（格式和圖照編輯框裡的樣子）。';

COMMENT ON COLUMN mail.mail.text IS '純文字版的內文：[mail] 人員在 WebMail 寫的信、[draft]、[signature] 由觸發器照 html 算（mail.plain），以前只有純文字的是寫的字。[received] 這封信的純文字版；只有 html 版的由觸發器照 html 算。[signature] 最多 1,000 個字（換行、圖不算字）。';

COMMENT ON COLUMN mail.mail.template_id IS '用哪一份範本：message_template 的 code（例：account_welcome）；以前的信寫的是 Resend 後台的範本編號，一樣對得回範本。';

COMMENT ON COLUMN mail.mail.template_variables IS '範本裡要換上的值，一個變數一個鍵（Resend 的 template.variables）。';

COMMENT ON COLUMN mail.mail.attachments IS '附件，一個一個元素，形狀照 Resend：{"filename", "path" 或 "content", "content_type", "content_id"}；一封合計最多 40MB。[file] 只有一個元素：{"filename", "content"（base64）, "content_type"}；WebMail 的信的附件都是 file 那幾列，寄的時候 vw_mail 把它們接進來。';

COMMENT ON COLUMN mail.mail.headers IS '自訂信件標頭，一個標頭一個鍵（Resend 的 headers）。[rule] 條件和動作：{"when": {"sender" 寄件者包含、"recipient" 收件者或副本包含、"subject" 主旨包含、"body" 內文包含、"without" 不包含這些字（主旨和內文都沒有），值是那一段字（1–200 個字，比對不分大小寫）；"attachment": true 有附件}, "then": {"move": 移到哪一個信件匣（代號同 move 的 box）、"read": true 標成已讀取、"flag": true 加旗標、"tag": 加哪一種分類（代號同 tag 的 outcome）、"delete": true 刪除}}；沒填的條件、沒勾的動作沒有那個鍵，填了的條件全部符合才做。[move][read][flag][tag] 規則做的寫 {"rule": 規則的編號}，人自己做的是空的。';




COMMENT ON COLUMN mail.mail.status_code IS '[mail] 改成 start、result 記錄之前，Resend 回的 HTTP 狀態碼（舊的信才有）；[result] 寄件服務回的狀態碼（SMTP 的回覆碼或 HTTP 狀態碼）。';

COMMENT ON COLUMN mail.mail.response IS '[mail] 改成 start、result 記錄之前，Resend 回的內容（舊的信才有）；[result] 寄件服務回的內容原樣記下。';

COMMENT ON COLUMN mail.mail.secret IS '[mail] 範本變數中不能明文存的部分（例：密碼、加入碼）：JSON 以 mail 庫的鑰匙（設定 app.mail_key）用 pgp_sym_encrypt 鎖住；vw_mail 解開後併進範本變數。';

COMMENT ON COLUMN mail.mail.box IS '[move] 搬到哪一個信件匣：inbox 收件匣、sent 寄件備份、deleted 刪除的郵件、junk 垃圾郵件、gone 永久刪除（不再出現），或自己開的資料夾的 id。';

COMMENT ON COLUMN mail.mail.size IS '[file] 這個檔幾個位元組。';

COMMENT ON COLUMN mail.mail.created_at IS '這一筆寫進來的時刻。';

COMMENT ON COLUMN mail.mail.updated_at IS '最後一次改動的時刻。';

ALTER TABLE ONLY mail.mail
    ADD CONSTRAINT mail_pkey PRIMARY KEY (id);

-- 人員在 WebMail 寫的內文、收到只有 html 版的信：純文字版照 html 算
CREATE TRIGGER mail_fill_text BEFORE INSERT OR UPDATE ON mail.mail FOR EACH ROW EXECUTE FUNCTION mail.fill_text();

CREATE TRIGGER mail_keep_created_at BEFORE UPDATE ON mail.mail FOR EACH ROW EXECUTE FUNCTION mail.keep_created_at();

CREATE TRIGGER mail_moddatetime BEFORE UPDATE ON mail.mail FOR EACH ROW EXECUTE FUNCTION mail.moddatetime('updated_at');

CREATE TRIGGER mail_seal_secret BEFORE INSERT ON mail.mail FOR EACH ROW EXECUTE FUNCTION mail.seal_secret();

CREATE TRIGGER mail_notify_queued AFTER INSERT ON mail.mail FOR EACH ROW WHEN (new.type IN ('mail', 'retry')) EXECUTE FUNCTION mail.notify_queued('mail_queued');

-- 同一封信、同一次只能有一列 start、一列 result：寫不進 start 的那一支 Worker 就不寄
CREATE UNIQUE INDEX mail_start ON mail.mail (mail_id, attempt) WHERE type = 'start';

CREATE UNIQUE INDEX mail_result ON mail.mail (mail_id, attempt) WHERE type = 'result';

CREATE INDEX mail_of ON mail.mail (mail_id, type);

-- 信進收件匣（收到的信寫進來、人把信從垃圾郵件搬回收件匣）：照收信的人的規則寫 move、read、flag、tag；等到交易結束前才跑，收到的信的附件已經寫好
CREATE CONSTRAINT TRIGGER mail_apply_rules AFTER INSERT ON mail.mail DEFERRABLE INITIALLY DEFERRED FOR EACH ROW
    WHEN (new.type = 'received' OR (new.type = 'move' AND new.box = 'inbox' AND new.headers IS NULL)) EXECUTE FUNCTION mail.apply_rules();

-- 刪掉一個資料夾：子資料夾和移到它的規則一起刪
CREATE TRIGGER mail_drop_folder AFTER DELETE ON mail.mail FOR EACH ROW WHEN (old.type = 'folder') EXECUTE FUNCTION mail.drop_folder();

-- 一個人只有一份簽名
CREATE UNIQUE INDEX mail_signature ON mail.mail (account_id) WHERE type = 'signature';

ALTER TABLE ONLY mail.mail
    ADD CONSTRAINT mail_signature_long CHECK (type <> 'signature' OR char_length(replace(COALESCE(text, ''), E'\n', '')) <= 1000),
    ADD CONSTRAINT mail_rule_when CHECK (type <> 'rule' OR COALESCE(btrim(COALESCE(headers #>> '{when,sender}', '')) <> ''
                                                             OR btrim(COALESCE(headers #>> '{when,recipient}', '')) <> ''
                                                             OR btrim(COALESCE(headers #>> '{when,subject}', '')) <> ''
                                                             OR btrim(COALESCE(headers #>> '{when,body}', '')) <> ''
                                                             OR btrim(COALESCE(headers #>> '{when,without}', '')) <> ''
                                                             OR headers #> '{when,attachment}' = 'true'::jsonb, false)),
    ADD CONSTRAINT mail_rule_then CHECK (type <> 'rule' OR COALESCE(headers -> 'then' ?| ARRAY['move', 'read', 'flag', 'tag', 'delete'], false)),
    ADD CONSTRAINT mail_rule_long CHECK (type <> 'rule' OR GREATEST(char_length(COALESCE(headers #>> '{when,sender}', '')), char_length(COALESCE(headers #>> '{when,recipient}', '')),
                                                             char_length(COALESCE(headers #>> '{when,subject}', '')), char_length(COALESCE(headers #>> '{when,body}', '')),
                                                             char_length(COALESCE(headers #>> '{when,without}', ''))) <= 200),
    ADD CONSTRAINT mail_rule_box CHECK (type <> 'rule' OR NOT COALESCE(headers -> 'then' ? 'move', false) OR btrim(COALESCE(headers #>> '{then,move}', '')) <> ''),
    ADD CONSTRAINT mail_rule_tag CHECK (type <> 'rule' OR NOT COALESCE(headers -> 'then' ? 'tag', false) OR COALESCE(headers #>> '{then,tag}', '') IN ('red', 'orange', 'yellow', 'green', 'blue', 'purple'));

COMMENT ON COLUMN mail.mail.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。[mail] 在 WebMail 寄這封信的人；[received] 收這封信的人；其他 WebMail 的列是做這件事的人。';

ALTER TABLE mail.mail ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON mail.mail USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

-- Kunigo.MailJob 要寄每一個人在 WebMail 寫的信：它開連線時把 app.role 寫成 mailjob，讀寫整張表
CREATE POLICY role ON mail.mail USING (current_setting('app.role', true) = 'mailjob');

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE mail.mail TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA mail TO kunigo;
