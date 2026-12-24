-- 次數清單：讓黑名單、監控台看得到擋下幾次
CREATE VIEW detection_count.vw_detection_count WITH (security_invoker = true) AS
 SELECT c.id, c.type, c.rule_id, c.value, c.item, c.clears, c.source, c.trace_id, c.event_id, c.block_id, c.slot, c.amount, c.created_at, c.updated_at
   FROM detection_count.detection_count AS c;

COMMENT ON VIEW detection_count.vw_detection_count IS '次數：符合規則的每一次，和黑名單的每一筆每 5 分鐘擋下幾次；欄位的意思同 detection_count。';

GRANT SELECT ON detection_count.vw_detection_count TO kunigo, edgejob, mailjob;
