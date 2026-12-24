-- 站台金鑰清單：讓站台讀回網址金鑰和 Data Protection 的每一把金鑰、每一次撤銷
CREATE VIEW site_key.vw_site_key WITH (security_invoker = true) AS
SELECT k.id, k.type, k.name, k.content, k.created_at
  FROM site_key.site_key AS k;

COMMENT ON VIEW site_key.vw_site_key IS '站台的金鑰：網址金鑰，與產生的每一把、每一次撤銷，站台啟動時整份讀回去。';

COMMENT ON COLUMN site_key.vw_site_key.id IS '流水號，越大越晚寫進來。';

COMMENT ON COLUMN site_key.vw_site_key.type IS 'route＝網址金鑰；key＝一把金鑰；revoke＝一次撤銷。';

COMMENT ON COLUMN site_key.vw_site_key.name IS '站台給這一列的名字。';

COMMENT ON COLUMN site_key.vw_site_key.content IS '[route] 網址金鑰；[key][revoke] Data Protection 的 XML，原樣。';

COMMENT ON COLUMN site_key.vw_site_key.created_at IS '寫進來的時刻。';

GRANT SELECT ON site_key.vw_site_key TO kunigo;
