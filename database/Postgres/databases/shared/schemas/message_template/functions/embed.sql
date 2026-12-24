-- 內嵌圖片：把內文裡的 cid: 圖換成圖本身，讓畫面直接顯示內文
CREATE OR REPLACE FUNCTION message_template.embed(body text) RETURNS text LANGUAGE plpgsql STABLE AS $$
DECLARE
    item record;
BEGIN
    IF body IS NULL THEN
        RETURN NULL;
    END IF;
    FOR item IN SELECT i.code, i.content_type, i.content FROM message_template.message_template AS i
                 WHERE i.type = 'image' AND body LIKE '%cid:' || i.code || '%' LOOP
        body := replace(body, 'cid:' || item.code, 'data:' || item.content_type || ';base64,' || replace(encode(item.content, 'base64'), E'\n', ''));
    END LOOP;
    RETURN body;
END;
$$;

COMMENT ON FUNCTION message_template.embed(text) IS '把內文裡的 cid:<圖的 code> 換成圖本身（data: 網址）；用不到的圖不換。';
