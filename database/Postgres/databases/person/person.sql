-- 人員：全公司的人員、組織與職位；Kunigo、Worker 都從這裡拿人
CREATE DATABASE person;

ALTER DATABASE person SET search_path = principal, access_key, mail;

\connect person

DROP SCHEMA public;
