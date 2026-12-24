-- 主題 principal：人員、組織與職位（本體在 shared 庫，這裡只放連過去的外部表）
CREATE SCHEMA principal;

COMMENT ON SCHEMA principal IS '人員、組織與職位';

GRANT USAGE ON SCHEMA principal TO kunigo;
