-- 站台樣式的規則：寫進來之前擋下畫面用不了的
CREATE OR REPLACE FUNCTION site_style.check_style() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.type = 'style' THEN
        NEW.title := btrim(regexp_replace(COALESCE(NEW.title, ''), '\s+', ' ', 'g'));
        NEW.description := btrim(regexp_replace(COALESCE(NEW.description, ''), '\s+', ' ', 'g'));
        NEW.is_listed := COALESCE(NEW.is_listed, false);
        NEW.accent := lower(btrim(NEW.accent));
        NEW.wall_color := NULLIF(lower(btrim(NEW.wall_color)), '');
        NEW.client_logo := NULLIF(NEW.client_logo, '');
        NEW.share := NULLIF(NEW.share, '');
        PERFORM public.refuse(
            CASE WHEN char_length(NEW.title) NOT BETWEEN 1 AND 50 THEN '標題要 1–50 個字' END,
            CASE WHEN char_length(NEW.description) > 200 THEN '描述最多 200 個字' END,
            CASE WHEN COALESCE(NEW.accent, '') !~ '^#[0-9a-f]{6}$' THEN '主色要寫成 # 加 6 碼，例：#2c5fa8' END,
            CASE WHEN NEW.wall_color !~ '^#[0-9a-f]{6}$' THEN '背景的顏色要寫成 # 加 6 碼，例：#f2f2f1' END,
            CASE WHEN NOT site_style.is_logo(NEW.logo) THEN '標誌要放一張圖' END,
            CASE WHEN NEW.client_logo IS NOT NULL AND NOT site_style.is_logo(NEW.client_logo) THEN '客戶頁標誌要放一張圖' END,
            CASE WHEN NEW.share IS NOT NULL AND site_style.url(NEW.share) IS NULL THEN '分享時的圖要放一張圖' END,
            CASE WHEN site_style.url(NEW.wall) IS NULL THEN '登入頁的背景要放一張圖' END);
    ELSIF NEW.path IS NULL AND pg_trigger_depth() = 1 THEN
        PERFORM public.refuse(
            CASE WHEN NOT (NEW.content_type = 'image/png' AND substring(NEW.content FROM 1 FOR 8) = '\x89504e470d0a1a0a'
                           OR NEW.content_type = 'image/jpeg' AND substring(NEW.content FROM 1 FOR 3) = '\xffd8ff') THEN '要放圖檔（PNG、JPG、WebP、SVG）' END,
            CASE WHEN octet_length(NEW.content) > 10485760 THEN '圖檔最大 10 MB' END,
            CASE WHEN NOT COALESCE(NEW.width BETWEEN 1 AND 4000 AND NEW.height BETWEEN 1 AND 4000, false)
                      OR NEW.content_type = 'image/png' AND substring(NEW.content FROM 17 FOR 8) <> int4send(NEW.width) || int4send(NEW.height)
                      OR NEW.code !~ '^[0-9a-f]{32}(-(48|96|180|192|512))?$'
                      OR concat(NEW.plate_light, NEW.plate_dark) !~ '^(#[0-9a-f]{6}){0,2}$' THEN '這張圖讀不出來，換一張' END);
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION site_style.check_style() IS '站台樣式寫進來之前（觸發器 site_style_check）：標題 1–50 個字、描述最多 200 個字、顏色是 # 加 6 碼、每一張圖要是有的；圖照檔頭認格式，只收 PNG、JPG，寬高要跟檔裡的一樣。每一個原因一次說完。';
