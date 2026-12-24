-- 只留信箱：把「名稱 <信箱>」換成裡面的信箱，給事件紀錄和規則比對
CREATE OR REPLACE FUNCTION mail.bare(address text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT lower(COALESCE(substring(address FROM '<([^<>]*)>\s*$'), address));
$$;

COMMENT ON FUNCTION mail.bare(text) IS '「名稱 <信箱>」裡的信箱，小寫；只有信箱的原樣換成小寫；空的是空的。';

GRANT EXECUTE ON FUNCTION mail.bare(text) TO edgejob, mailjob;
