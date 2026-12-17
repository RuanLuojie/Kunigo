CREATE TABLE detection_count.detection_count (
    rule_id integer NOT NULL,
    value text NOT NULL,
    bucket_at timestamp with time zone NOT NULL,
    hits integer NOT NULL,
    account_id integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

COMMENT ON TABLE detection_count.detection_count IS '判定的計數：一條規則、一個對象、一秒一列，記那一秒符合規則的事件有幾件；判定時加總時間窗內的格子，不必每次把 event_log 重數一遍。過了時間窗的格子由判定順手刪掉。由觸發器 event_log_judge 寫（看請求內容的規則一次就算，不用計數），人不寫。';

COMMENT ON COLUMN detection_count.detection_count.rule_id IS '哪一條規則，指 detection_rule.id；規則刪掉，它的計數跟著刪。';

COMMENT ON COLUMN detection_count.detection_count.value IS '那條規則分組的對象的值（同 block_list.value）。';

COMMENT ON COLUMN detection_count.detection_count.bucket_at IS '哪一秒（取到秒）。';

COMMENT ON COLUMN detection_count.detection_count.hits IS '那一秒符合規則的事件有幾件。';

COMMENT ON COLUMN detection_count.detection_count.created_at IS '這一格第一次加一的時刻。';

COMMENT ON COLUMN detection_count.detection_count.updated_at IS '這一格最後一次加一的時刻。';

ALTER TABLE ONLY detection_count.detection_count
    ADD CONSTRAINT detection_count_pkey PRIMARY KEY (rule_id, value, bucket_at);

CREATE INDEX detection_count_rule_bucket ON detection_count.detection_count USING btree (rule_id, bucket_at);

CREATE TRIGGER detection_count_keep_created_at BEFORE UPDATE ON detection_count.detection_count FOR EACH ROW EXECUTE FUNCTION event_log.keep_created_at();

CREATE TRIGGER detection_count_moddatetime BEFORE UPDATE ON detection_count.detection_count FOR EACH ROW EXECUTE FUNCTION event_log.moddatetime('updated_at');

ALTER TABLE ONLY detection_count.detection_count
    ADD CONSTRAINT detection_count_rule_fkey FOREIGN KEY (rule_id) REFERENCES detection_rule.detection_rule(id) ON DELETE CASCADE;

COMMENT ON COLUMN detection_count.detection_count.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

ALTER TABLE detection_count.detection_count ENABLE ROW LEVEL SECURITY;

CREATE POLICY see ON detection_count.detection_count USING (account_id IS NULL OR account_id = NULLIF(current_setting('app.account_id', true), '')::int);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE detection_count.detection_count TO kunigo;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA detection_count TO kunigo;
