-- 人員：本體在 person 庫的 principal.vw_principal，欄位照對方的建；PM 的畫面拿人員的名字
IMPORT FOREIGN SCHEMA principal LIMIT TO (vw_principal) FROM SERVER person INTO principal;

GRANT SELECT ON principal.vw_principal TO kunigo;
