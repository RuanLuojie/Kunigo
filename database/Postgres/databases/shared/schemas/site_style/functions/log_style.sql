-- 站台樣式的紀錄：誰改了哪一格
CREATE OR REPLACE FUNCTION site_style.log_style() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    old site_style.site_style%ROWTYPE;
BEGIN
    SELECT * INTO old FROM site_style.site_style AS s WHERE s.type = 'style' AND s.id < NEW.id ORDER BY s.id DESC LIMIT 1;
    PERFORM event_log.log_change('service', 'style', '站台樣式', 'update', (
        SELECT jsonb_agg(jsonb_build_object('name', n.name,
                                            'from', CASE WHEN n.kept IS NULL THEN n.was WHEN n.was = n.kept THEN n.basic WHEN n.was ~ '^#' THEN n.was ELSE '放上來的圖' END,
                                            'to', CASE WHEN n.kept IS NULL THEN n.now WHEN n.now = n.kept THEN n.basic WHEN n.now ~ '^#' THEN n.now WHEN n.now = n.was THEN '放上來的圖' ELSE '新放的圖' END))
          FROM (VALUES ('標題', (old.title)::text, (NEW.title)::text, NULL, NULL),
                       ('標誌', old.logo, NEW.logo, 'kunigo', 'Kunigo 的標誌'),
                       ('客戶頁標誌', COALESCE(old.client_logo, 'logo'), COALESCE(NEW.client_logo, 'logo'), 'logo', '用標誌'),
                       ('描述', old.description, NEW.description, NULL, NULL),
                       ('分享時的圖', COALESCE(old.share, 'logo'), COALESCE(NEW.share, 'logo'), 'logo', '用標誌'),
                       ('搜尋引擎收錄', CASE WHEN old.is_listed THEN '開' ELSE '關' END, CASE WHEN NEW.is_listed THEN '開' ELSE '關' END, NULL, NULL),
                       ('主色', old.accent, NEW.accent, NULL, NULL),
                       ('登入頁的背景', COALESCE(old.wall_color, old.wall), COALESCE(NEW.wall_color, NEW.wall), 'room', 'Kunigo 的圖')) AS n(name, was, now, kept, basic)));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION site_style.log_style() IS '登入的人儲存站台樣式時，在監控台設定的「站台樣式」記一筆紀錄：每一格各從什麼改成什麼；圖寫是 Kunigo 的、用標誌，還是放上來的。';
