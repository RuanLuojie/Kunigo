-- 主題 address：公司信箱、註冊用信箱的轉寄和收信交給 Cloudflare 的紀錄
CREATE SCHEMA address;

COMMENT ON SCHEMA address IS '公司信箱和轉寄到的本人信箱';

GRANT USAGE ON SCHEMA address TO kunigo, edgejob;
