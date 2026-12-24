-- IP 範圍：手上有哪幾份資料，給 Kunigo.EdgeJob 看跟著這一版出去的那幾份放好了沒；雲端機房的清單，給監控台的「防火牆」列
CREATE VIEW ip_range.vw_ip_range WITH (security_invoker = true) AS
SELECT r.id, r.type, r.source, r.asn, r.name, r.created_at
  FROM ip_range.ip_range AS r
 WHERE (r.type)::text IN ('batch', 'cloud');

COMMENT ON VIEW ip_range.vw_ip_range IS 'IP 範圍的資料：放好的每一份（batch）、雲端機房的清單（cloud）。';

COMMENT ON COLUMN ip_range.vw_ip_range.id IS '[batch、cloud] 那一列的流水號。';

COMMENT ON COLUMN ip_range.vw_ip_range.type IS 'batch＝一份資料放好了；cloud＝一家雲端機房。';

COMMENT ON COLUMN ip_range.vw_ip_range.source IS '哪一份資料，例：dbip-country-lite-2026-12。';

COMMENT ON COLUMN ip_range.vw_ip_range.asn IS '[cloud] 網路編號（AS 編號）。';

COMMENT ON COLUMN ip_range.vw_ip_range.name IS '[cloud] 那一家的名稱。';

COMMENT ON COLUMN ip_range.vw_ip_range.created_at IS '[batch] 放好的時刻；[cloud] 加進清單的時刻。';

GRANT SELECT ON ip_range.vw_ip_range TO kunigo, edgejob;
