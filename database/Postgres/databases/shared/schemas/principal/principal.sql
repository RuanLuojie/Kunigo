-- 主體（principal）：人員、角色與組織
CREATE SCHEMA principal;

COMMENT ON SCHEMA principal IS '人員、組織與職位';

GRANT USAGE ON SCHEMA principal TO kunigo, mailjob, edgejob;
