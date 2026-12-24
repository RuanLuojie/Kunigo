-- 預設站台樣式：跟著程式出去的標誌、圖示、登入頁的圖，和 Kunigo 原本的那一份樣式；再跑一次換成這一版的，存過又跟原本一樣的也跟著換，改過的照改的
INSERT INTO site_style.site_style AS t (type, code, is_default, path) VALUES
	('image', 'kunigo', true, '/logo.svg'),
	('image', 'kunigo-tab', true, '/favicon.svg'),
	('image', 'kunigo-48', true, '/favicon.ico'),
	('image', 'kunigo-180', true, '/apple-touch-icon.png'),
	('image', 'kunigo-192', true, '/icon-192.png'),
	('image', 'kunigo-512', true, '/icon-512.png'),
	('image', 'room', true, '/Saas/img/login-wall.svg')
ON CONFLICT (code) WHERE type = 'image' DO UPDATE SET path = EXCLUDED.path;

INSERT INTO site_style.site_style AS t (type, is_default, title, description, is_listed, accent, logo, wall) VALUES
	('style', true, 'Kunigo', '公司人員用公司信箱登入的入口', false, '#2c5fa8', 'kunigo', 'room')
ON CONFLICT (type) WHERE type = 'style' AND is_default DO UPDATE SET id = CASE WHEN (SELECT (s.title, s.description, s.is_listed, s.accent, s.logo, s.client_logo, s.share, s.wall, s.wall_color) IS NOT DISTINCT FROM (t.title, t.description, t.is_listed, t.accent, t.logo, t.client_logo, t.share, t.wall, t.wall_color) FROM site_style.site_style AS s WHERE s.type = 'style' ORDER BY s.id DESC LIMIT 1) THEN nextval('site_style.site_style_id_seq') ELSE t.id END,
    (title, description, is_listed, accent, logo, client_logo, share, wall, wall_color) = (EXCLUDED.title, EXCLUDED.description, EXCLUDED.is_listed, EXCLUDED.accent, EXCLUDED.logo, EXCLUDED.client_logo, EXCLUDED.share, EXCLUDED.wall, EXCLUDED.wall_color);
