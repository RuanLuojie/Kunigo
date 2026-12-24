-- 範本可用欄位：讓放範本的人知道寫哪些字，系統自己帶得出內容
CREATE OR REPLACE FUNCTION contract.known_fields() RETURNS TABLE(id bigint, name text, kind text, source text, "position" bigint)
    LANGUAGE sql STABLE
    AS $$
    SELECT f.id, f.name::text, f.fields ->> 'kind', f.fields ->> 'from', row_number() OVER (ORDER BY f.fields ->> 'kind' DESC, f.id)
      FROM contract.contract AS f
     WHERE f.type = 'field';
$$;

COMMENT ON FUNCTION contract.known_fields() IS '合約範本裡寫 {{名稱}} 系統就換上內容的欄位（contract 的 field 那幾列）：whole＝整份合約一個值；each＝報價單每一項一個值，要寫在表格的同一列；source 是內容從哪裡來，position 是排的順序。';
