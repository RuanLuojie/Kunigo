-- 把一串 AD 換成名稱，照給的順序用「、」接起來；找不到的那一個寫它的 AD
CREATE FUNCTION principal.names_of(nos text[]) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT string_agg(COALESCE((p.name)::text, n.no), '、' ORDER BY n.seat)
      FROM unnest(nos) WITH ORDINALITY AS n(no, seat)
      LEFT JOIN principal.principal AS p ON (p.employee_no)::text = n.no;
$$;

COMMENT ON FUNCTION principal.names_of(text[]) IS '把一串 AD 換成名稱，照給的順序用「、」接起來；一個都沒有是空的。';
