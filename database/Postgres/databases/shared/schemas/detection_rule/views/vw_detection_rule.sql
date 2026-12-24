-- 偵測規則清單：判斷每一件事時照它讀，防火牆那一頁列出、修改也讀它
CREATE VIEW detection_rule.vw_detection_rule WITH (security_invoker = true) AS
 SELECT r.id, r.title, r.condition, r.parsed, r.window_seconds, r.max_count, r.group_by, r.split_by, r.count_by, r.cleared_by, r.ipv4_prefix, r.ipv6_prefix,
        r.blocks, r.block_by, r.own_count, r.spares_used, r.new_device_only, r.hold_seconds, r.notice_code, r.updated_at,
        r.id < 1000 AS is_builtin,
        (SELECT s.amount FROM detection_rule.span(r.window_seconds) AS s) AS window_amount,
        (SELECT s.unit FROM detection_rule.span(r.window_seconds) AS s) AS window_unit,
        (SELECT s.amount FROM detection_rule.span(r.hold_seconds) AS s) AS hold_amount,
        COALESCE((SELECT s.unit FROM detection_rule.span(r.hold_seconds) AS s), 86400) AS hold_unit,
        (SELECT t.count_text FROM detection_rule.texts(to_jsonb(r), (SELECT detection_rule.names())) AS t) AS count_text,
        (SELECT t.does_text FROM detection_rule.texts(to_jsonb(r), (SELECT detection_rule.names())) AS t) AS does_text
   FROM detection_rule.detection_rule AS r;

COMMENT ON VIEW detection_rule.vw_detection_rule IS '偵測規則，一條一列；判斷每一件事、放上 Cloudflare、防火牆那一頁都照這一支讀，沒寫的欄位意思同 detection_rule。';

COMMENT ON COLUMN detection_rule.vw_detection_rule.is_builtin IS 'true＝Kunigo 出的，更新時換成新版的；false＝架站的人加的。';
COMMENT ON COLUMN detection_rule.vw_detection_rule.window_amount IS '統計時間：幾個單位（表單的數字那一格）。';
COMMENT ON COLUMN detection_rule.vw_detection_rule.window_unit IS '統計時間：一個單位是幾秒（86400、3600、60、1）。';
COMMENT ON COLUMN detection_rule.vw_detection_rule.hold_amount IS '封鎖時間：幾個單位；永久是空的。';
COMMENT ON COLUMN detection_rule.vw_detection_rule.hold_unit IS '封鎖時間：一個單位是幾秒；永久的是一天。';
COMMENT ON COLUMN detection_rule.vw_detection_rule.count_text IS '怎麼數，畫面上的字，例：15 分鐘內同一個信箱滿 5 次。';
COMMENT ON COLUMN detection_rule.vw_detection_rule.does_text IS '中了做什麼，畫面上的字，例：封鎖 1 天。';

GRANT SELECT ON detection_rule.vw_detection_rule TO kunigo, edgejob, mailjob;
