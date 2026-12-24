-- 站台樣式：現在用的、Kunigo 原本的，和放上來的圖
CREATE VIEW site_style.vw_site_style WITH (security_invoker = true) AS
SELECT s.id,
       k.type,
       NULL::text AS code,
       (s.title)::text AS title,
       (s.description)::text AS description,
       s.is_listed,
       (s.accent)::text AS accent,
       (s.logo)::text AS logo,
       (s.client_logo)::text AS client_logo,
       (s.share)::text AS share,
       (s.wall)::text AS wall,
       (s.wall_color)::text AS wall_color,
       l.theme,
       l.ink,
       l.logo_url,
       l.logo_plate,
       l.tab_url,
       l.icon_url,
       l.touch_url,
       l.small_url,
       l.large_url,
       l.client_url,
       l.client_plate,
       l.client_tab_url,
       l.client_icon_url,
       l.client_large_url,
       l.share_url,
       l.wall_url,
       (SELECT (b.name)::text FROM brand.vw_brand AS b) AS company,
       NULL::bytea AS content,
       NULL::text AS content_type
  FROM (VALUES ('style'), ('default')) AS k(type)
 CROSS JOIN LATERAL (SELECT * FROM site_style.site_style AS n WHERE n.type = 'style' AND (n.is_default OR k.type = 'style') ORDER BY n.id DESC LIMIT 1) AS s
 CROSS JOIN LATERAL site_style.look(s.logo, s.client_logo, s.share, s.wall, s.accent) AS l
UNION ALL
SELECT i.id, 'image', (i.code)::text, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, i.content, (i.content_type)::text
  FROM site_style.site_style AS i
 WHERE i.type = 'image' AND i.path IS NULL;

COMMENT ON VIEW site_style.vw_site_style IS '站台樣式：type 是 style 的一列是現在用的，default 的一列是 Kunigo 原本的；image 一列是一張放上來的圖。';

COMMENT ON COLUMN site_style.vw_site_style.id IS '編號。';

COMMENT ON COLUMN site_style.vw_site_style.type IS 'style＝現在用的樣式；default＝Kunigo 原本的；image＝一張圖。';

COMMENT ON COLUMN site_style.vw_site_style.code IS '[image] 圖的名字。';

COMMENT ON COLUMN site_style.vw_site_style.title IS '[style][default] 標題。';

COMMENT ON COLUMN site_style.vw_site_style.description IS '[style][default] 描述。';

COMMENT ON COLUMN site_style.vw_site_style.is_listed IS '[style][default] 搜尋引擎找不找得到登入頁。';

COMMENT ON COLUMN site_style.vw_site_style.accent IS '[style][default] 主色，# 加 6 碼。';

COMMENT ON COLUMN site_style.vw_site_style.logo IS '[style][default] 標誌是哪一張圖。';

COMMENT ON COLUMN site_style.vw_site_style.client_logo IS '[style][default] 客戶頁標誌是哪一張圖；空的是用標誌那一張。';

COMMENT ON COLUMN site_style.vw_site_style.share IS '[style][default] 分享時的圖是哪一張；空的是用標誌。';

COMMENT ON COLUMN site_style.vw_site_style.wall IS '[style][default] 登入頁背景的圖是哪一張。';

COMMENT ON COLUMN site_style.vw_site_style.wall_color IS '[style][default] 登入頁背景的顏色；空的是用圖。';

COMMENT ON COLUMN site_style.vw_site_style.theme IS '[style][default] 主色算出來的樣式變數，放進樣式表就能用。';

COMMENT ON COLUMN site_style.vw_site_style.ink IS '[style][default] 主色上的字：light＝淺色；dark＝深色。';

COMMENT ON COLUMN site_style.vw_site_style.logo_url IS '[style][default] 標誌的網址。';

COMMENT ON COLUMN site_style.vw_site_style.logo_plate IS '[style][default] 標誌後面要墊的顏色；不用墊是空的。';

COMMENT ON COLUMN site_style.vw_site_style.tab_url IS '[style][default] 瀏覽器分頁圖示的網址，分頁列是深色時自己換底。';

COMMENT ON COLUMN site_style.vw_site_style.icon_url IS '[style][default] 48 像素圖示的網址。';

COMMENT ON COLUMN site_style.vw_site_style.touch_url IS '[style][default] 180 像素圖示的網址，iPhone 加到桌面用。';

COMMENT ON COLUMN site_style.vw_site_style.small_url IS '[style][default] 192 像素圖示的網址。';

COMMENT ON COLUMN site_style.vw_site_style.large_url IS '[style][default] 512 像素圖示的網址。';

COMMENT ON COLUMN site_style.vw_site_style.client_url IS '[style][default] 客戶頁標誌的網址；沒放過是標誌的。';

COMMENT ON COLUMN site_style.vw_site_style.client_plate IS '[style][default] 客戶頁標誌後面要墊的顏色；不用墊是空的。';

COMMENT ON COLUMN site_style.vw_site_style.client_tab_url IS '[style][default] 給客戶看的頁在瀏覽器分頁上的圖示。';

COMMENT ON COLUMN site_style.vw_site_style.client_icon_url IS '[style][default] 給客戶看的頁的 48 像素圖示。';

COMMENT ON COLUMN site_style.vw_site_style.client_large_url IS '[style][default] 客戶頁標誌的 512 像素圖示。';

COMMENT ON COLUMN site_style.vw_site_style.share_url IS '[style][default] 分享站台網址時的圖；沒放過是標誌的 512 像素圖示。';

COMMENT ON COLUMN site_style.vw_site_style.wall_url IS '[style][default] 登入頁背景的圖的網址。';

COMMENT ON COLUMN site_style.vw_site_style.company IS '[style][default] 公司名稱：給客戶的網址貼出去時寫的名字；還沒建公司是空的。';

COMMENT ON COLUMN site_style.vw_site_style.content IS '[image] 圖檔。';

COMMENT ON COLUMN site_style.vw_site_style.content_type IS '[image] 圖檔的格式，例 image/png。';

GRANT SELECT ON site_style.vw_site_style TO kunigo;
