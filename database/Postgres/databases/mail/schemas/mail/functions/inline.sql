-- 人員在 WebMail 寫的信要寄出去時：內文裡每一張 data: 網址的圖（PNG、JPG、GIF）換成 cid:<代號>，圖本身放進 images，寄的時候夾在信裡、照代號顯示在原來的位置，不變成附件
--   代號是圖的內容（base64）的 md5，同一張圖放好幾次只夾一份
--   images 一張一個元素 {"cid", "content_type", "content"（base64）}，形狀和範本的圖一樣；沒有圖是空的
CREATE FUNCTION mail.inline(body text, OUT html text, OUT images jsonb)
    LANGUAGE plpgsql IMMUTABLE STRICT
    AS $$
DECLARE
    one record;
BEGIN
    html := body;
    FOR one IN SELECT DISTINCT m[1] AS kind, m[2] AS content
                 FROM regexp_matches(body, 'data:(image/(?:png|jpeg|gif));base64,([A-Za-z0-9+/=]+)', 'gi') AS m
    LOOP
        html := replace(html, 'data:' || one.kind || ';base64,' || one.content, 'cid:' || md5(one.content));
        images := COALESCE(images, '[]'::jsonb) || jsonb_build_array(jsonb_build_object('cid', md5(one.content), 'content_type', lower(one.kind), 'content', one.content));
    END LOOP;
END;
$$;

COMMENT ON FUNCTION mail.inline(text) IS '人員在 WebMail 寫的信要寄出去時：內文裡 data: 網址的圖換成 cid:<圖的 md5>，圖放進 images（{"cid", "content_type", "content"}），寄的時候夾在信裡、顯示在原來的位置。';
