-- 服務設定（service）：監控台「設定」的卡片，從寄件服務、Cloudflare、偵測規則、公司資料算
CREATE SCHEMA service;

COMMENT ON SCHEMA service IS '服務設定的卡片';

GRANT USAGE ON SCHEMA service TO kunigo;
