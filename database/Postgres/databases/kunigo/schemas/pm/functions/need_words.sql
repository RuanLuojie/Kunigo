-- 需求查詢的關鍵字：把一段字拆成比對用的詞，英文數字整段一個、中文每兩個字一個
CREATE OR REPLACE FUNCTION pm.need_words(p_text text) RETURNS SETOF text
    LANGUAGE sql
    IMMUTABLE
    AS $$
SELECT x.word
  FROM regexp_matches(lower(p_text), '[a-z0-9][a-z0-9_.+#-]*|[㐀-鿿]+', 'g') AS r(m),
       LATERAL (
           SELECT rtrim(r.m[1], '.-') AS word WHERE ascii(r.m[1]) < 13312 AND length(r.m[1]) >= 2
           UNION ALL
           SELECT substr(r.m[1], i, 2) FROM generate_series(1, GREATEST(1, length(r.m[1]) - 1)) AS i WHERE ascii(r.m[1]) >= 13312
       ) AS x;
$$;

COMMENT ON FUNCTION pm.need_words(text) IS '需求查詢的關鍵字：英文數字一段一個詞，中文每兩個字一個詞。';
