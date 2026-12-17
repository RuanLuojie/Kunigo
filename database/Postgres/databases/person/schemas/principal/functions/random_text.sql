-- 從 chars 裡隨機挑 count 個字（用 pgcrypto 的亂數，不用 random()）
CREATE FUNCTION principal.random_text(chars text, count integer) RETURNS text LANGUAGE sql VOLATILE AS $$
    SELECT string_agg(substr(chars, (get_byte(b, i) % length(chars)) + 1, 1), '' ORDER BY i)
      FROM (SELECT principal.gen_random_bytes(count) AS b) AS r, generate_series(0, count - 1) AS i;
$$;

COMMENT ON FUNCTION principal.random_text(text, integer) IS '從 chars 裡隨機挑 count 個字。';
