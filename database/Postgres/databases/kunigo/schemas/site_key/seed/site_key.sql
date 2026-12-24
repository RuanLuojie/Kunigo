-- 網址金鑰：建庫時隨機產生，每個部署自己一把
INSERT INTO site_key.site_key (type, name, content)
SELECT 'route', 'route', encode(public.gen_random_bytes(32), 'base64') WHERE NOT EXISTS (SELECT 1 FROM site_key.site_key AS k WHERE k.type = 'route');
