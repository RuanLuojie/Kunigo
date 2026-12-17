-- 功能（資產）：本體在 access 庫的 asset_registry.asset_registry；這裡只用來把人員、角色、組織拿到的功能代碼換成名稱，照網址找到一個畫面的按鈕，只掛用得到的欄
CREATE FOREIGN TABLE asset_registry.asset_registry (
    type character varying(20),
    code character varying(50),
    title character varying(100),
    url character varying(500),
    sort_order integer
)
SERVER access
OPTIONS (schema_name 'asset_registry', table_name 'asset_registry');

COMMENT ON FOREIGN TABLE asset_registry.asset_registry IS '本體在 access 庫的 asset_registry.asset_registry；這裡只用來把功能代碼換成名稱。';

GRANT SELECT ON asset_registry.asset_registry TO kunigo;
