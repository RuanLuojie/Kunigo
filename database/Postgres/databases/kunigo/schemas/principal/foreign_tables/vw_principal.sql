-- 人員：本體在 shared 庫的 principal.vw_principal，欄位照對方的建；案件、通訊、保險箱拿人員
IMPORT FOREIGN SCHEMA principal LIMIT TO (vw_principal) FROM SERVER shared INTO principal;

GRANT SELECT ON principal.vw_principal TO kunigo;
