-- 清掉沒用到的圖：放上來卻沒有儲存進任何一版的，隔天刪掉
CREATE OR REPLACE FUNCTION message_template.drop_images() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM message_template.message_template AS i
     WHERE i.type = 'image' AND NOT i.is_default AND i.created_at < now() - interval '1 day'
       AND NOT EXISTS (SELECT 1 FROM message_template.message_template AS u
                        WHERE u.type <> 'image' AND strpos(concat(u.blocks::text, u.style::text), '"' || i.code || '"') > 0);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION message_template.drop_images() IS '有新的圖放上來時，刪掉一天以前放的、每一版的信和樣子都沒用到的圖。';
