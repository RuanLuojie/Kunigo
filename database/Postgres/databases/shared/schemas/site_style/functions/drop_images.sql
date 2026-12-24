-- 清掉沒用到的圖：放上來卻沒有儲存的，隔天刪掉
CREATE OR REPLACE FUNCTION site_style.drop_images() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM site_style.site_style AS i
     WHERE i.type = 'image' AND i.path IS NULL AND i.created_at < now() - interval '1 day'
       AND NOT EXISTS (SELECT 1 FROM site_style.site_style AS u WHERE u.type = 'style' AND split_part(i.code, '-', 1) IN (u.logo, u.client_logo, u.share, u.wall));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION site_style.drop_images() IS '有新的圖放上來時，刪掉一天以前放的、每一次儲存都沒用到的圖。';
