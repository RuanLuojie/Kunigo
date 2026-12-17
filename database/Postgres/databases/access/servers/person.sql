-- 連到同一台的 person 庫；程式帳號 kunigo 用 kunigo 連過去，看得到哪幾列照那一庫的 Row-Level Security
CREATE SERVER person FOREIGN DATA WRAPPER postgres_fdw OPTIONS (
    application_name '%a',
    dbname 'person',
    host '/var/run/postgresql',
    keep_connections 'off',
    port '5432'
);

CREATE USER MAPPING FOR kunigo SERVER person OPTIONS (
    password_required 'false',
    "user" 'kunigo'
);

CREATE USER MAPPING FOR postgres SERVER person OPTIONS (
    "user" 'postgres'
);
