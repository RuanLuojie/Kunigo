\if :{?window}
\else
\set window :ENCODING
\endif
\encoding UTF8
-- 更新資料庫：停掉三支程式之後，在放新版 Kunigo 的資料夾，用最高權限的帳號執行 psql -h localhost -U postgres -f database/Postgres/update.sql
-- 從哪一版都一次換到這一版；一個庫一次算數，中途停掉，正在換的那個庫是更新之前的樣子，再執行一次接著做完
\set ON_ERROR_STOP on
\set QUIET on
\set VERBOSITY terse
\pset format unaligned
\pset tuples_only on
SET client_min_messages = warning;
\ir steps/screen.sql
\ir version.sql

SELECT count(*) = 2 AS is_current FROM pg_db_role_setting AS s JOIN pg_database AS d ON d.oid = s.setdatabase WHERE d.datname IN ('shared', 'kunigo') AND s.setrole = 0 AND 'app.version=' || :'version' = ANY (s.setconfig) \gset
\if :is_current
\set say 'Kunigo 的資料庫已經是 ' :version '，這一次什麼都沒有動。'
\ir steps/say.sql
\quit
\endif

-- 動手之前先看：有一樣不對就不改
SELECT set_config('app.next', :'version', false) AS next \gset
DO $$
DECLARE
    next integer[] := string_to_array(current_setting('app.next'), '.');
    reasons text[] := ARRAY[
        CASE WHEN NOT (SELECT r.rolsuper FROM pg_roles AS r WHERE r.rolname = current_user) THEN current_user || ' 不是最高權限的帳號。指令裡 -U 後面改成裝 Postgres 時的帳號（通常是 postgres），再執行一次。' END,
        CASE WHEN (SELECT count(*) FROM pg_database AS d WHERE d.datname IN ('shared', 'kunigo') AND shobj_description(d.oid, 'pg_database') = 'Kunigo 的資料庫') < 2 THEN '這個 Postgres 裡沒有建好的 Kunigo 資料庫。第一次裝要執行的是 database/Postgres/init.sql。' END,
        (SELECT '這幾支程式還開著，先停掉再執行一次：' || string_agg(DISTINCT CASE a.usename WHEN 'kunigo' THEN 'Kunigo（站台）' WHEN 'mailjob' THEN 'Kunigo.MailJob（寄信）' ELSE 'Kunigo.EdgeJob（資安）' END, '、') FROM pg_stat_activity AS a WHERE a.usename IN ('kunigo', 'mailjob', 'edgejob') AND a.application_name <> 'waiting' HAVING count(*) > 0),
        (SELECT '資料庫已經是比較新的版本 ' || max(split_part(t.line, '=', 2)) || '，這一份 SQL 是 ' || current_setting('app.next') || '。換成比較新的那一包 Kunigo，再執行一次。' FROM pg_db_role_setting AS s JOIN pg_database AS d ON d.oid = s.setdatabase, unnest(s.setconfig) AS t(line)
          WHERE d.datname IN ('shared', 'kunigo') AND s.setrole = 0 AND t.line LIKE 'app.version=%' AND string_to_array(split_part(t.line, '=', 2), '.')::integer[] > next HAVING count(*) > 0)];
BEGIN
    reasons := array_remove(reasons, NULL);
    IF cardinality(reasons) > 0 THEN
        PERFORM set_config('client_encoding', current_setting('app.screen'), false);
        RAISE EXCEPTION E'資料庫沒有更新，什麼都沒有動。\n%', array_to_string(reasons, E'\n');
    END IF;
END;
$$;

\set say '正在更新第一個庫 shared……如果停在這裡：兩個庫都還是更新之前的樣子。照下面寫的原因改好，再執行一次同一行；想先用原本的那一版，直接再打開它。'
\ir steps/say.sql
\set is_new false
\connect shared
\ir steps/screen.sql
SELECT string_to_array(current_setting('app.version'), '.') AS was \gset
\ir databases/shared/build.sql
\set say 'shared 換好了，正在更新第二個庫 kunigo……如果停在這裡：shared 已經是新的一版，kunigo 還是更新之前的樣子，三支程式先不要打開。照下面寫的原因改好，再執行一次同一行，就接著做完。'
\ir steps/say.sql
\connect kunigo
\ir steps/screen.sql
SELECT string_to_array(current_setting('app.version'), '.') AS was \gset
\ir databases/kunigo/build.sql

\set say 'Kunigo 的資料庫更新好了，版本是 ' :version '。'
\ir steps/say.sql
