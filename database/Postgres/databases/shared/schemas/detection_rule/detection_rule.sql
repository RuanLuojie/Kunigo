-- 主題 detection_rule：偵測規則（從事件裡看出攻擊和帳號異常，決定擋還是寄安全信）
CREATE SCHEMA detection_rule;

COMMENT ON SCHEMA detection_rule IS '偵測規則';

GRANT USAGE ON SCHEMA detection_rule TO kunigo, edgejob, mailjob;
