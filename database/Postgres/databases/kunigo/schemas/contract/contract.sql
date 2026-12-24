-- 合約主題：公司自己的合約範本，和每一張訂單照範本產生的合約
CREATE SCHEMA contract;

COMMENT ON SCHEMA contract IS '合約範本，和每一張訂單的合約';

GRANT USAGE ON SCHEMA contract TO kunigo;
