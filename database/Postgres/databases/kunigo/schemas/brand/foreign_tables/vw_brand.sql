-- 公司資料外部表：讓案件、設計稿、通訊的時間照公司設定的時區寫，合約寫得出公司名稱
CREATE FOREIGN TABLE brand.vw_brand (
    name character varying(100),
    time_zone character varying(50)
)
SERVER shared
OPTIONS (schema_name 'brand', table_name 'vw_brand');

COMMENT ON FOREIGN TABLE brand.vw_brand IS '本體在 shared 庫的 brand.vw_brand；這裡只用名稱和時區。';

COMMENT ON COLUMN brand.vw_brand.name IS '公司名稱。';

COMMENT ON COLUMN brand.vw_brand.time_zone IS '公司設定的時區。';

GRANT SELECT ON TABLE brand.vw_brand TO kunigo;
