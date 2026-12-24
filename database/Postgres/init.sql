\if :{?window}
\else
\set window :ENCODING
\endif
\encoding UTF8
-- 建資料庫：在放 Kunigo 的資料夾，用最高權限的帳號執行 psql -h localhost -U postgres -f database/Postgres/init.sql
-- 有設定檔不見了的，後面加 -v lost=yes，一起重新寫好
-- 建三支程式的帳號、shared 和 kunigo 兩個庫、起始資料，把三支程式的設定檔寫進 settings；已經建好的不動，上次沒建完的重新建
\set ON_ERROR_STOP on
\set QUIET on
\set VERBOSITY terse
\pset format unaligned
\pset tuples_only on
SET client_min_messages = warning;
\ir steps/screen.sql
\ir version.sql

-- 建之前先看：有一樣不對就什麼都不建
SELECT count(*) = 2 AS is_built FROM pg_database AS d WHERE d.datname IN ('shared', 'kunigo') AND shobj_description(d.oid, 'pg_database') = 'Kunigo 的資料庫' \gset
\if :is_built
\set say 'Kunigo 的資料庫已經建好了，這一次什麼都沒有動。'
\ir steps/say.sql
\if :{?lost}
\if :lost
\ir settings.sql
\endif
\endif
\quit
\endif
DO $$
DECLARE
    reasons text[] := ARRAY[
        CASE WHEN current_setting('server_version_num')::integer < 160000 THEN 'Postgres 是 ' || current_setting('server_version') || '，太舊。裝 16 以上的版本，再執行一次。' END,
        CASE WHEN NOT (SELECT r.rolsuper FROM pg_roles AS r WHERE r.rolname = current_user) THEN current_user || ' 不是最高權限的帳號。指令裡 -U 後面改成裝 Postgres 時的帳號（通常是 postgres），再執行一次。' END,
        (SELECT '少了 Postgres 附的擴充功能 ' || string_agg(e.name, '、') || '。Linux 要另外裝 postgresql-contrib，裝好再執行一次。' FROM unnest(ARRAY['moddatetime', 'pgcrypto', 'postgres_fdw']) AS e(name) WHERE NOT EXISTS (SELECT 1 FROM pg_available_extensions AS a WHERE a.name = e.name) HAVING count(*) > 0),
        (SELECT '這個 Postgres 裡已經有別人的資料庫叫 ' || string_agg(d.datname, '、') || '，Kunigo 要用同樣的名字。換一個 Postgres，或把它改名，再執行一次。' FROM pg_database AS d WHERE d.datname IN ('shared', 'kunigo') AND COALESCE(shobj_description(d.oid, 'pg_database'), '') NOT LIKE 'Kunigo 的資料庫%' HAVING count(*) > 0),
        (SELECT '這個 Postgres 裡已經有別人的帳號叫 ' || string_agg(r.rolname, '、') || '，Kunigo 要用同樣的名字。換一個 Postgres，或把它改名，再執行一次。' FROM pg_roles AS r WHERE r.rolname IN ('kunigo', 'mailjob', 'edgejob') AND COALESCE(shobj_description(r.oid, 'pg_authid'), '') NOT LIKE 'Kunigo 的%' HAVING count(*) > 0)];
BEGIN
    reasons := array_remove(reasons, NULL);
    IF cardinality(reasons) > 0 THEN
        PERFORM set_config('client_encoding', current_setting('app.screen'), false);
        RAISE EXCEPTION E'資料庫沒有建，什麼都沒有動。\n%', array_to_string(reasons, E'\n');
    END IF;
END;
$$;

-- 上一次建到一半停掉的：拿掉，重新建
SELECT format('DROP DATABASE %I', d.datname) FROM pg_database AS d WHERE d.datname IN ('shared', 'kunigo') \gexec
SELECT format('DROP ROLE %I', r.rolname) FROM pg_roles AS r WHERE r.rolname IN ('kunigo', 'mailjob', 'edgejob') \gexec

\ir steps/passwords.sql

\set say '正在建 Kunigo 的資料庫……'
\ir steps/say.sql
\ir roles/edgejob.sql
\ir roles/kunigo.sql
\ir roles/mailjob.sql

\set is_new true
\ir databases/shared/shared.sql
\connect shared
\ir steps/screen.sql
\ir databases/shared/build.sql

\ir databases/kunigo/kunigo.sql
\connect kunigo
\ir steps/screen.sql
\ir databases/kunigo/build.sql

COMMENT ON DATABASE shared IS 'Kunigo 的資料庫';
COMMENT ON DATABASE kunigo IS 'Kunigo 的資料庫';

\set say 'Kunigo 的資料庫建好了，三支程式的設定檔寫在 settings 資料夾。'
\ir steps/say.sql
