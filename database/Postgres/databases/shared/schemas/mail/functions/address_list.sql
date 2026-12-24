-- 收件者清單：把一串信箱拆成一個一個，拿掉空的和自己的信箱，同一個信箱只留一次；存草稿、寄出、回覆和全部回覆帶好的收件者、副本都照它
CREATE OR REPLACE FUNCTION mail.address_list(addresses text[], mine text DEFAULT NULL) RETURNS text[]
    LANGUAGE sql IMMUTABLE
    AS $$
SELECT COALESCE(array_agg(x.one ORDER BY x.n), '{}')
  FROM (SELECT DISTINCT ON (lower(t.one)) t.one, t.n
          FROM regexp_split_to_table(array_to_string(addresses, ','), '[,，;；\s　]+') WITH ORDINALITY AS t(one, n)
         WHERE t.one <> '' AND lower(t.one) IS DISTINCT FROM lower(mine)
         ORDER BY lower(t.one), t.n) AS x;
$$;

COMMENT ON FUNCTION mail.address_list(text[], text) IS '信箱（addresses，一個元素可以有好幾個）照逗號、分號、空白拆開，拿掉空的和 mine（自己的公司信箱，不分大小寫，整個一樣才算；空的就不拿），同一個信箱只留第一次出現的，照原本的順序；沒有是空的陣列。';
