-- 報價主題：PM 開給客戶的報價單，和客戶送出的申請
CREATE SCHEMA quotation;

COMMENT ON SCHEMA quotation IS '報價單，和客戶在報價單下面送出的申請';

GRANT USAGE ON SCHEMA quotation TO kunigo;
