-- 寄信：要寄的信、公司信箱、信的範本、公司資料
CREATE DATABASE mail;

ALTER DATABASE mail SET search_path = mail, message_template, sender, brand;
ALTER DATABASE mail SET jit = off;

-- 加密信裡的密碼、加入碼和寄件服務的密碼用的鑰匙；建庫時隨機產生，只存在這一庫的設定，不放 repo、不放 .env
SELECT format('ALTER DATABASE mail SET app.mail_key = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

\connect mail

DROP SCHEMA public;
