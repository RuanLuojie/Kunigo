-- 主題 detection_count：照偵測規則數的次數
CREATE SCHEMA detection_count;

COMMENT ON SCHEMA detection_count IS '照偵測規則數的次數';

GRANT USAGE ON SCHEMA detection_count TO kunigo, edgejob, mailjob;
