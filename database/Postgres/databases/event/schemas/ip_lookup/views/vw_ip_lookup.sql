-- 每一件查詢一列：最後一次 start 與它的 result；state 是 done（查到）、rejected（被拒絕）、stuck（過了時限沒結果，要重查）、running（還在查）
-- 每個 IP 每一種查詢的最新結果：latest 是 true 的那一列
CREATE VIEW ip_lookup.vw_ip_lookup WITH (security_invoker = true) AS
 WITH attempts AS (
         SELECT s.lookup_no, s.attempt, s.check_type, s.ip_address, s.deadline, s.created_at AS started_at,
            r.outcome, r.reason, r.source, r.host_name, r.is_listed, r.score, r.created_at AS finished_at,
            row_number() OVER (PARTITION BY s.lookup_no ORDER BY s.attempt DESC) AS sort
           FROM ip_lookup.ip_lookup s
             LEFT JOIN ip_lookup.ip_lookup r ON (r.type)::text = 'result'::text AND r.lookup_no = s.lookup_no AND r.attempt = s.attempt
          WHERE (s.type)::text = 'start'::text
        ), lookups AS (
         SELECT a.*,
            CASE WHEN a.outcome IS NOT NULL THEN a.outcome::text WHEN a.deadline < now() THEN 'stuck'::text ELSE 'running'::text END AS state
           FROM attempts a
          WHERE a.sort = 1
        )
 SELECT l.lookup_no, l.attempt, l.check_type, l.ip_address, l.deadline, l.state, l.reason, l.source, l.host_name, l.is_listed, l.score, l.started_at, l.finished_at,
    (l.state = 'done' AND l.finished_at = max(l.finished_at) FILTER (WHERE l.state = 'done') OVER (PARTITION BY l.ip_address, l.check_type)) AS latest
   FROM lookups l;

COMMENT ON VIEW ip_lookup.vw_ip_lookup IS '每一件 IP 查詢一列（最後一次的 start 與 result）：state 是 done、rejected、stuck（過了時限沒結果，程式寫下一次的 start 重查）、running；latest 標出每個 IP 每一種查詢最新查到的那一件。';

COMMENT ON COLUMN ip_lookup.vw_ip_lookup.state IS 'done＝查到；rejected＝對方拒絕；stuck＝過了時限還沒結果，要重查；running＝還在查。';

COMMENT ON COLUMN ip_lookup.vw_ip_lookup.latest IS '這個 IP、這一種查詢最新查到（done）的那一件。';

GRANT SELECT ON TABLE ip_lookup.vw_ip_lookup TO kunigo;
