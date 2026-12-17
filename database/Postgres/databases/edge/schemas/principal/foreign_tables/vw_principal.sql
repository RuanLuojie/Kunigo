-- 本體在 person 庫的 principal.vw_principal；這裡只拿人員轉寄、收信要用的欄：誰、帳號編號、公司信箱、本人信箱、狀態
CREATE FOREIGN TABLE principal.vw_principal (
    id integer,
    type character varying(20),
    employee_no character varying(40),
    name character varying(100),
    english_name character varying(100),
    email character varying(255),
    forward_to character varying(255),
    state text,
    ready_at timestamp with time zone,
    suspended_at timestamp with time zone,
    deleted_at timestamp with time zone,
    created_at timestamp with time zone
)
SERVER person
OPTIONS (schema_name 'principal', table_name 'vw_principal');

COMMENT ON FOREIGN TABLE principal.vw_principal IS '本體在 person 庫的 principal.vw_principal：人員和他現在的狀態。';

GRANT SELECT ON principal.vw_principal TO kunigo;
