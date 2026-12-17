-- 登入：Kunigo 的登入、裝置、加入碼、外洩檢查，和功能目錄
CREATE DATABASE access;

ALTER DATABASE access SET search_path = access_key, leak_entry, asset_registry, principal, event_log, mail, message_template, site_key;
ALTER DATABASE access SET jit = off;

-- 登入問鹽時，對不到人的信箱用這把鑰匙算一組固定的假鹽（看不出信箱存不存在）；建庫時隨機產生，只存在這一庫的設定裡
SELECT format('ALTER DATABASE access SET app.salt_secret = %L', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')) \gexec

\connect access

DROP SCHEMA public;
