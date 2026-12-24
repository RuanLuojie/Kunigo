-- 樣式用在畫面上的樣子：每一張圖的網址、標誌後面要墊的底、主色算出來的顏色；儲存的和還沒儲存的都用它算
CREATE OR REPLACE FUNCTION site_style.look(logo text, client_logo text, share text, wall text, accent text)
    RETURNS TABLE(theme text, ink text, logo_url text, logo_plate text, tab_url text, icon_url text, touch_url text, small_url text, large_url text,
                  client_url text, client_plate text, client_tab_url text, client_icon_url text, client_large_url text, share_url text, wall_url text)
    LANGUAGE sql STABLE
    AS $$
    SELECT concat('--accent:', look.accent,
                  ';--accent-hover:', public.mix(look.accent, g.away, 0.16),
                  ';--accent-press:', public.mix(look.accent, g.away, 0.28),
                  ';--fg-on-accent:', g.ink,
                  ';--accent-text:', t.text,
                  ';--accent-text-hover:', public.mix(t.text, '#000000', 0.16),
                  ';--accent-bg:rgba(', public.rgb(t.text), ', .09)',
                  ';--bs-link-color-rgb:', public.rgb(t.text),
                  ';--bs-link-hover-color-rgb:', public.rgb(public.mix(t.text, '#000000', 0.16)),
                  ';--bs-primary-rgb:', public.rgb(t.text),
                  ';--bs-primary-border-subtle:rgba(', public.rgb(t.text), ', .3)'),
           CASE g.ink WHEN '#fbfbfa' THEN 'light' ELSE 'dark' END,
           site_style.url(look.logo), (l.plate_light)::text, site_style.url(look.logo || '-tab'), site_style.url(look.logo || '-48'),
           site_style.url(look.logo || '-180'), site_style.url(look.logo || '-192'), site_style.url(look.logo || '-512'),
           site_style.url(c.code), (c.plate_light)::text, site_style.url(c.code || '-tab'), site_style.url(c.code || '-48'), site_style.url(c.code || '-512'),
           COALESCE(site_style.url(look.share), site_style.url(look.logo || '-512')),
           site_style.url(look.wall)
      FROM site_style.site_style AS l
      JOIN site_style.site_style AS c ON c.type = 'image' AND c.code = COALESCE(look.client_logo, look.logo)
     CROSS JOIN LATERAL (SELECT i.ink, CASE WHEN public.brightness(look.accent) > CASE i.ink WHEN '#fbfbfa' THEN 0.02 ELSE 0.6 END THEN '#000000' ELSE '#ffffff' END AS away FROM (SELECT public.ink_on(look.accent, '#fbfbfa', '#000000') AS ink OFFSET 0) AS i OFFSET 0) AS g
     CROSS JOIN LATERAL (SELECT public.readable(look.accent, public.mix('#f0f0ee', look.accent, 0.09)) AS text OFFSET 0) AS t
     WHERE l.type = 'image' AND l.code = look.logo;
$$;

COMMENT ON FUNCTION site_style.look(text, text, text, text, text) IS '一份站台樣式用在畫面上的樣子：給標誌、客戶頁標誌、分享時的圖、登入頁的圖的 code 和主色，回每一張圖的網址、標誌在淺色底上要墊的底、主色算出來的樣式變數（滑過、按下往跟字色相反的那一邊調；主色當字用時調到在最深的底和淡底上都看得清楚）和主色上的字是淺的還是深的。';
