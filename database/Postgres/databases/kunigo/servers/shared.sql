-- shared 連線：讓站台自己的庫讀人員、登入，把紀錄寫進事件；用站台的帳號連，照那一庫的 Row-Level Security 看列
SELECT format('CREATE SERVER shared FOREIGN DATA WRAPPER postgres_fdw OPTIONS (application_name ''%%a'', dbname ''shared'', host ''localhost'', keep_connections ''off'', port %L)', current_setting('port')) \gexec

CREATE USER MAPPING FOR kunigo SERVER shared OPTIONS (
    password_required 'false',
    password :'kunigo_password',
    "user" 'kunigo'
);

CREATE USER MAPPING FOR CURRENT_USER SERVER shared OPTIONS (
    password :'kunigo_password',
    "user" 'kunigo'
);
