-- 監控台（watch）：寄信、資安現在怎麼樣，從黑名單、寄信紀錄、發生過的事算
CREATE SCHEMA watch;

COMMENT ON SCHEMA watch IS '監控台';

GRANT USAGE ON SCHEMA watch TO kunigo;
