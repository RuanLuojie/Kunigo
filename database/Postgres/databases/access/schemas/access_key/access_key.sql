-- 主題 access_key：登入、裝置、加入碼、簽過名的請求
CREATE SCHEMA access_key;

COMMENT ON SCHEMA access_key IS '登入、裝置、加入碼、簽過名的請求';

GRANT USAGE ON SCHEMA access_key TO kunigo;
