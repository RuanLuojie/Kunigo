-- 能當標誌的圖：連同每一種大小的圖示都有
CREATE OR REPLACE FUNCTION site_style.is_logo(code text) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT count(*) = 5 FROM unnest(ARRAY['-tab', '-48', '-180', '-192', '-512']) AS k(size) WHERE site_style.url(is_logo.code || k.size) IS NOT NULL;
$$;

COMMENT ON FUNCTION site_style.is_logo(text) IS '這張圖能不能當標誌：瀏覽器分頁、手機桌面、分享要的每一種大小的圖示都有。';
