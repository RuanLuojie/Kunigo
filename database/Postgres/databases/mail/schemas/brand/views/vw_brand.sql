-- 公司資料，給站台和寄信讀
CREATE VIEW brand.vw_brand WITH (security_invoker = true) AS
SELECT b.id,
       b.name,
       b.domain,
       b.support_email,
       b.sender,
       b.site,
       b.created_at,
       b.updated_at
  FROM brand.brand AS b
 ORDER BY b.id;

COMMENT ON VIEW brand.vw_brand IS '公司資料，一家公司一列；寄信和畫面用第一列。';

COMMENT ON COLUMN brand.vw_brand.name IS '公司名稱。';

COMMENT ON COLUMN brand.vw_brand.domain IS '公司網域。';

COMMENT ON COLUMN brand.vw_brand.support_email IS '客服信箱。';

COMMENT ON COLUMN brand.vw_brand.sender IS '通知信的寄件人。';

COMMENT ON COLUMN brand.vw_brand.site IS '站台網址。';

GRANT SELECT ON brand.vw_brand TO kunigo;
