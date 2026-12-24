-- 拆 PLAN：對話裡放了 PLAN.md 時拆成一行一行的需求，讓 PM 能查
CREATE OR REPLACE FUNCTION pm.split_plan() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    plan text;
    block text;
    lines text[];
    cut integer;
BEGIN
    BEGIN
        plan := convert_from(NEW.content, 'UTF8');
    EXCEPTION WHEN character_not_in_repertoire OR untranslatable_character THEN
        PERFORM public.refuse('「' || NEW.name || '」讀不出字：檔案要用 UTF-8 存，存好再放一次');
    END;

    FOREACH block IN ARRAY string_to_array(replace(COALESCE(plan, ''), E'\r', ''), E'\n\n') LOOP
        SELECT array_agg(s.t ORDER BY s.o) INTO lines
          FROM (SELECT regexp_replace(u.l, '^\s+|\s+$', '', 'g') AS t, u.o FROM unnest(string_to_array(block, E'\n')) WITH ORDINALITY AS u(l, o)) s
         WHERE s.t <> '';
        CONTINUE WHEN lines IS NULL;

        cut := strpos(lines[1], '：');
        INSERT INTO pm.pm (type, request_id, customer_id, parent_id, actor_no, name, size, body)
        SELECT 'need', NEW.request_id, NEW.customer_id, NEW.id, NEW.actor_no,
               left(CASE WHEN cut = 0 THEN lines[1] ELSE left(lines[1], cut - 1) END, 255),
               (u.o - 1)::integer,
               CASE WHEN u.o = 1 THEN CASE WHEN cut = 0 THEN '' ELSE substr(lines[1], cut + 1) END
                    WHEN u.l LIKE '-%' THEN regexp_replace(substr(u.l, 2), '^\s+', '')
                    ELSE u.l END
          FROM unnest(lines) WITH ORDINALITY AS u(l, o)
         ORDER BY u.o;
    END LOOP;
    PERFORM public.refuse(CASE WHEN NOT EXISTS (SELECT 1 FROM pm.pm n WHERE n.type = 'need' AND n.parent_id = NEW.id) THEN '「' || NEW.name || '」裡沒有字，寫好再放一次' END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION pm.split_plan() IS 'pm 新增一列對話裡的 PLAN.md（file）之後（觸發器 pm_split_plan）：拆成需求的一行一行，每一行寫一列 need（parent_id 指到這個檔，size 是第幾行，第 0 行是那一段的目的）；讀不出字、裡面沒有字的擋下，整則不寫，前一份照舊。';
