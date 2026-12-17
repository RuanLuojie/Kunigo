-- 需求：本體在 service 庫的 pm.vw_pm；這裡只拿轉成向量要用的那幾欄。逐欄寫出，建立時不必連到對方。
CREATE FOREIGN TABLE pm.vw_pm (
    type character varying(20),
    id character varying(64),
    name character varying(255),
    body text
)
SERVER service
OPTIONS (schema_name 'pm', table_name 'vw_pm');

COMMENT ON FOREIGN TABLE pm.vw_pm IS 'PM 的頁讀的每一列（本體在 service 庫），欄位的意思見那一庫的 pm.vw_pm；這裡只用 need（需求的一行）：id 是那一行的編號、name 是那一段的名稱、body 是那一行的原文。';

GRANT SELECT ON pm.vw_pm TO kunigo;
