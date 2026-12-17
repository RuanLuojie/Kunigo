-- 人員：本體在 person 庫的 principal.vw_principal，欄位照對方的建；寄安全信時拿本人的名字和信箱
IMPORT FOREIGN SCHEMA principal LIMIT TO (vw_principal) FROM SERVER person INTO principal;

GRANT SELECT ON principal.vw_principal TO kunigo;
