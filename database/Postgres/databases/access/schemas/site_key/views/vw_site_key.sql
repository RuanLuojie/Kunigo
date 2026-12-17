-- 站台的金鑰：每一列原樣列出；哪幾把能用由站台照內容判斷
CREATE VIEW site_key.vw_site_key WITH (security_invoker = true) AS
SELECT k.id, k.type, k.name, k.xml, k.created_at
  FROM site_key.site_key AS k;

COMMENT ON VIEW site_key.vw_site_key IS '站台的金鑰：產生的每一把與每一次撤銷，站台啟動時整份讀回去。';

COMMENT ON COLUMN site_key.vw_site_key.id IS '流水號，越大越晚寫進來。';

COMMENT ON COLUMN site_key.vw_site_key.type IS 'key＝一把金鑰；revoke＝一次撤銷。';

COMMENT ON COLUMN site_key.vw_site_key.name IS '站台給這一列的名字。';

COMMENT ON COLUMN site_key.vw_site_key.xml IS '站台寫下的內容（Data Protection 的 XML），原樣。';

COMMENT ON COLUMN site_key.vw_site_key.created_at IS '寫進來的時刻。';

GRANT SELECT ON site_key.vw_site_key TO kunigo;
