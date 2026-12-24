-- 寫一份設定檔：資料庫在哪裡、這支程式的密碼；站台的多一格它自己用的埠
SELECT format(E'{\n  "Database": {\n    "Host": %s,\n    "Port": %s,\n    "Password": "%s"\n  }%s\n}', to_json(:'database_host'::text), :'PORT', :'database_password', :'site_settings');
