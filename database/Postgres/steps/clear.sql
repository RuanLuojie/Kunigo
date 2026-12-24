-- 騰出位置：架站的人自己加的 view 連同權限、說明先記下來，再拿掉 Kunigo 的函式、外部表、view，讓這一版的放進來；app.made 裡沒有的就是他自己加的
CREATE TEMPORARY TABLE own ON COMMIT DROP AS
WITH RECURSIVE made AS (
    SELECT unnest(string_to_array(current_setting('app.made', true), ',')) AS name
), thing AS (
    SELECT c.oid, 'pg_class'::regclass::oid AS class, format('%I.%I', n.nspname, c.relname) AS name, (c.relkind)::text AS kind
      FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
     WHERE c.relkind IN ('v', 'm', 'f') AND n.nspname !~ '^pg_' AND n.nspname <> 'information_schema'
    UNION ALL
    SELECT p.oid, 'pg_proc'::regclass::oid, format('%I.%I', n.nspname, p.proname), 'function'
      FROM pg_proc AS p JOIN pg_namespace AS n ON n.oid = p.pronamespace
     WHERE n.nspname !~ '^pg_' AND n.nspname <> 'information_schema'
), mine AS (
    SELECT t.oid, t.name, t.kind FROM thing AS t
     WHERE t.name NOT IN (SELECT m.name FROM made AS m)
       AND NOT EXISTS (SELECT 1 FROM pg_depend AS d WHERE d.classid = t.class AND d.objid = t.oid AND d.deptype = 'e')
), reads AS (
    SELECT DISTINCT r.ev_class AS oid, d.refobjid AS other
      FROM pg_rewrite AS r JOIN pg_depend AS d ON d.classid = 'pg_rewrite'::regclass AND d.objid = r.oid AND d.refclassid = 'pg_class'::regclass AND d.refobjid <> r.ev_class
), depth AS (
    SELECT m.oid, 0 AS place FROM mine AS m WHERE m.kind IN ('v', 'm')
    UNION
    SELECT r.oid, d.place + 1 FROM depth AS d JOIN reads AS r ON r.other = d.oid JOIN mine AS m ON m.oid = r.oid
)
SELECT m.name, m.kind, (SELECT max(d.place) FROM depth AS d WHERE d.oid = m.oid) AS place,
       CASE WHEN m.kind IN ('v', 'm') THEN array_to_string(ARRAY[
           format('CREATE %s %s%s AS %s', CASE m.kind WHEN 'm' THEN 'MATERIALIZED VIEW' ELSE 'VIEW' END, m.name,
                  (SELECT ' WITH (' || array_to_string(c.reloptions, ', ') || ')' FROM pg_class AS c WHERE c.oid = m.oid AND c.reloptions IS NOT NULL), pg_get_viewdef(m.oid)),
           (SELECT format('ALTER TABLE %s OWNER TO %I;', m.name, pg_get_userbyid(c.relowner)) FROM pg_class AS c WHERE c.oid = m.oid),
           (SELECT string_agg(format('GRANT %s ON %s TO %s%s;', a.privilege_type, m.name, CASE a.grantee WHEN 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(a.grantee)) END, CASE WHEN a.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END), E'\n')
              FROM pg_class AS c, aclexplode(c.relacl) AS a WHERE c.oid = m.oid AND a.grantee <> c.relowner),
           (SELECT string_agg(format('GRANT %s (%I) ON %s TO %s;', a.privilege_type, t.attname, m.name, CASE a.grantee WHEN 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(a.grantee)) END), E'\n')
              FROM pg_attribute AS t, aclexplode(t.attacl) AS a WHERE t.attrelid = m.oid),
           (SELECT string_agg(pg_get_indexdef(i.indexrelid) || ';', E'\n') FROM pg_index AS i WHERE i.indrelid = m.oid),
           (SELECT string_agg(pg_get_triggerdef(t.oid) || ';', E'\n') FROM pg_trigger AS t WHERE t.tgrelid = m.oid AND NOT t.tgisinternal),
           (SELECT string_agg(CASE e.objsubid WHEN 0 THEN format('COMMENT ON %s %s IS %L;', CASE m.kind WHEN 'm' THEN 'MATERIALIZED VIEW' ELSE 'VIEW' END, m.name, e.description)
                                   ELSE format('COMMENT ON COLUMN %s.%I IS %L;', m.name, (SELECT t.attname FROM pg_attribute AS t WHERE t.attrelid = m.oid AND t.attnum = e.objsubid), e.description) END, E'\n')
              FROM pg_description AS e WHERE e.classoid = 'pg_class'::regclass AND e.objoid = m.oid)], E'\n') END AS script
  FROM mine AS m;

-- 表自己的規則會讀 view，view 不在的時候先停
CREATE TEMPORARY TABLE rule ON COMMIT DROP AS
SELECT (t.tgrelid::regclass)::text AS name, t.tgname FROM pg_trigger AS t JOIN pg_class AS c ON c.oid = t.tgrelid WHERE NOT t.tgisinternal AND t.tgenabled = 'O' AND c.relkind IN ('r', 'p') AND c.relpersistence = 'p';

DO $$
DECLARE
    one record;
    views text;
BEGIN
    FOR one IN SELECT r.name, r.tgname FROM pg_temp.rule AS r LOOP
        EXECUTE format('ALTER TABLE %s DISABLE TRIGGER %I', one.name, one.tgname);
    END LOOP;
    FOR one IN SELECT o.name, o.kind FROM pg_temp.own AS o WHERE o.kind IN ('v', 'm') ORDER BY o.place DESC LOOP
        EXECUTE format('DROP %s %s', CASE one.kind WHEN 'm' THEN 'MATERIALIZED VIEW' ELSE 'VIEW' END, one.name);
    END LOOP;
    SELECT string_agg(format('%I.%I', n.nspname, c.relname), ', ') INTO views
      FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
     WHERE c.relkind = 'v' AND format('%I.%I', n.nspname, c.relname) = ANY (string_to_array(current_setting('app.made', true), ','));
    IF views IS NOT NULL THEN
        EXECUTE 'DROP VIEW ' || views;
    END IF;
    FOR one IN SELECT format('%I.%I', n.nspname, c.relname) AS name
                 FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
                WHERE c.relkind = 'f' AND format('%I.%I', n.nspname, c.relname) = ANY (string_to_array(current_setting('app.made', true), ',')) LOOP
        EXECUTE 'DROP FOREIGN TABLE ' || one.name;
    END LOOP;
    -- 表在用的函式留著，等這一版的直接換上去
    FOR one IN SELECT (p.oid::regprocedure)::text AS name
                 FROM pg_proc AS p JOIN pg_namespace AS n ON n.oid = p.pronamespace
                WHERE format('%I.%I', n.nspname, p.proname) = ANY (string_to_array(current_setting('app.made', true), ','))
                  AND NOT EXISTS (SELECT 1 FROM pg_depend AS d WHERE d.refclassid = 'pg_proc'::regclass AND d.refobjid = p.oid) LOOP
        EXECUTE 'DROP FUNCTION ' || one.name;
    END LOOP;
END;
$$;
