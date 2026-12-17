-- 人員、組織與職位；本體在 person 庫的 principal.principal，欄位照對方的建
IMPORT FOREIGN SCHEMA principal LIMIT TO (principal) FROM SERVER person INTO principal;

GRANT SELECT, UPDATE ON principal.principal TO kunigo;
