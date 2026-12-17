-- 服務：客戶、案件和案件的設計稿
CREATE DATABASE service;

ALTER DATABASE service SET search_path = request, customer;

ALTER DATABASE service CONNECTION LIMIT 30;
ALTER DATABASE service SET jit = off;

\connect service

DROP SCHEMA public;
