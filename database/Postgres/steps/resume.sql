-- 表自己的規則照常：這一版的 view 都在了，起始資料照規則放進去
DO $$
DECLARE
    one record;
BEGIN
    FOR one IN SELECT r.name, r.tgname FROM pg_temp.rule AS r WHERE EXISTS (SELECT 1 FROM pg_trigger AS t WHERE t.tgrelid = to_regclass(r.name) AND t.tgname = r.tgname) LOOP
        EXECUTE format('ALTER TABLE %s ENABLE TRIGGER %I', one.name, one.tgname);
    END LOOP;
END;
$$;
