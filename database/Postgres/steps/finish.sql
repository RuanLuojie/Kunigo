-- 收尾：記下這一版放了哪些函式、外部表、view，把架站的人自己加的放回去，寫上這一庫是哪一版
DO $$
DECLARE
    one record;
BEGIN
    EXECUTE format('ALTER DATABASE %I SET app.made = %L', current_database(), (
        SELECT string_agg(DISTINCT t.name, ',')
          FROM (SELECT c.oid, 'pg_class'::regclass AS class, format('%I.%I', n.nspname, c.relname) AS name FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace WHERE c.relkind IN ('v', 'f') AND n.nspname !~ '^pg_' AND n.nspname <> 'information_schema'
                UNION ALL
                SELECT p.oid, 'pg_proc'::regclass, format('%I.%I', n.nspname, p.proname) FROM pg_proc AS p JOIN pg_namespace AS n ON n.oid = p.pronamespace WHERE n.nspname !~ '^pg_' AND n.nspname <> 'information_schema') AS t
         WHERE t.name NOT IN (SELECT o.name FROM pg_temp.own AS o)
           AND NOT EXISTS (SELECT 1 FROM pg_depend AS d WHERE d.classid = t.class AND d.objid = t.oid AND d.deptype = 'e')));
    FOR one IN SELECT o.name, o.script FROM pg_temp.own AS o WHERE o.kind IN ('v', 'm') ORDER BY o.place LOOP
        BEGIN
            EXECUTE one.script;
        EXCEPTION WHEN OTHERS THEN
            PERFORM set_config('client_encoding', current_setting('app.screen'), false);
            RAISE EXCEPTION E'% 庫沒有更新，還是更新之前的樣子。\n原因：你自己加的 % 用不了這一版的資料庫：%\n把它改好或先刪掉，再執行一次同一行。', current_database(), one.name, SQLERRM;
        END;
    END LOOP;
END;
$$;

ALTER DATABASE :"DBNAME" SET app.version = :'version';
