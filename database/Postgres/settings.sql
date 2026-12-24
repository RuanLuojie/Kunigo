\if :{?window}
\else
\set window :ENCODING
\endif
\encoding UTF8
-- 重寫設定檔：設定檔不見了的時候，在放 Kunigo 的資料夾，用最高權限的帳號執行 psql -h localhost -U postgres -f database/Postgres/settings.sql
-- 三支程式換一組新的密碼，寫進 settings；資料庫裡的東西都不動
\set ON_ERROR_STOP on
\set QUIET on
\set VERBOSITY terse
\pset format unaligned
\pset tuples_only on
SET client_min_messages = warning;
\ir steps/screen.sql

DO $$
BEGIN
    IF NOT (SELECT r.rolsuper FROM pg_roles AS r WHERE r.rolname = current_user) THEN
        PERFORM set_config('client_encoding', current_setting('app.screen'), false);
        RAISE EXCEPTION E'設定檔沒有重寫，什麼都沒有動。\n% 不是最高權限的帳號。指令裡 -U 後面改成裝 Postgres 時的帳號（通常是 postgres），再執行一次。', current_user;
    END IF;
    IF (SELECT count(*) FROM pg_database AS d WHERE d.datname IN ('shared', 'kunigo') AND shobj_description(d.oid, 'pg_database') = 'Kunigo 的資料庫') < 2 THEN
        PERFORM set_config('client_encoding', current_setting('app.screen'), false);
        RAISE EXCEPTION E'設定檔沒有重寫，什麼都沒有動。\n這個 Postgres 裡沒有建好的 Kunigo 資料庫。第一次裝要執行的是 database/Postgres/init.sql。';
    END IF;
END;
$$;

\ir steps/passwords.sql

\connect kunigo
\ir steps/screen.sql
BEGIN;
ALTER ROLE kunigo PASSWORD :'kunigo_password';
ALTER ROLE mailjob PASSWORD :'mailjob_password';
ALTER ROLE edgejob PASSWORD :'edgejob_password';
SELECT format('ALTER USER MAPPING FOR %I SERVER shared OPTIONS (SET password %L)', m.usename, :'kunigo_password') FROM pg_user_mappings AS m WHERE m.srvname = 'shared' \gexec
COMMIT;

\set say '三支程式的設定檔重新寫好了，在 settings 資料夾。還開著的程式重新打開。'
\ir steps/say.sql
