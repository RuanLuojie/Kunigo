-- 混色：從一個顏色往另一個顏色走一段，算出淡底、線、淡字的顏色
CREATE OR REPLACE FUNCTION public.mix(one text, other text, part numeric) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT '#' || string_agg(lpad(to_hex(round(get_byte(decode(substr(one, 2), 'hex'), s) * (1 - part) + get_byte(decode(substr(other, 2), 'hex'), s) * part)::integer), 2, '0'), '' ORDER BY s)
      FROM generate_series(0, 2) AS s;
$$;

COMMENT ON FUNCTION public.mix(text, text, numeric) IS '兩個顏色（# 加 6 碼）混在一起，part 是第二個顏色佔多少，0 到 1。';
