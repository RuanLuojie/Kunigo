-- 偵測規則：Kunigo 出的每一條（編號 1 到 999）；再跑一次換成這一版的，改過、刪過的回到這一版的樣子，架站的人加的不動
WITH made AS (
    SELECT v.*
      FROM (VALUES
	(1, '路徑穿越', 'path contains "../"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(2, '多重編碼', 'path contains "%25"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(3, '空字元', 'query contains "%00"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(4, '注入', 'query contains "<script"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(5, '注入', 'query contains "union select"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(6, '掃描', 'path contains ".php"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(7, '掃描', 'path contains "/.env"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(8, '同一來源大量請求', 'type = "request" and kind != "asset"', 'ip', 'employee_no', NULL, NULL, NULL, NULL, 10, 201, true, NULL, NULL, false, false, 10, NULL),
	(9, '同一網段大量請求', 'type = "request" and kind != "asset"', 'network', 'employee_no', NULL, NULL, NULL, 64, 10, 201, true, NULL, NULL, false, false, 10, NULL),
	(10, '同一來源大量登入失敗', 'type = "login_failed"', 'ip', NULL, NULL, NULL, NULL, NULL, 1800, 201, true, NULL, NULL, false, false, 1800, NULL),
	(11, '同一信箱被猜', 'type = "login_failed"', 'target', NULL, NULL, NULL, NULL, NULL, 1800, 10, true, NULL, NULL, false, true, 1800, NULL),
	(12, '陌生裝置連續打錯密碼', 'type = "login_failed" and reason = "wrong" and new_device = true', 'target', NULL, NULL, '{login,device_add,device_join}', NULL, NULL, 900, 5, true, NULL, NULL, false, true, 900, 'account_login_warning'),
	(13, '新裝置要求加入', 'type = "device_request"', 'account', NULL, NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_device_request'),
	(14, '新裝置用加入碼或設定連結加入', 'type = "device_join"', 'account', NULL, NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_device_added'),
	(15, '新裝置被核准加入', 'type = "device_add"', 'account', NULL, NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_device_added'),
	(16, '登出所有裝置', 'type = "logout_all"', 'account', NULL, NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_logout_all'),
	(17, '新國家登入，新裝置被核准', 'type = "device_add" and new_country = true', 'account', NULL, NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_new_country'),
	(18, '本人拒絕的新裝置', 'type = "device_refused"', 'ip', NULL, NULL, NULL, NULL, NULL, 60, 1, true, NULL, NULL, false, false, NULL, NULL),
	(19, '同一網段大量登入失敗', 'type = "login_failed"', 'network', NULL, NULL, NULL, NULL, 64, 1800, 201, true, NULL, NULL, false, false, 1800, NULL),
	(20, '新國家登入，新裝置用加入碼或設定連結加入', 'type = "device_join" and new_country = true', 'account', NULL, NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_new_country'),
	(21, '猜很多信箱', 'type = "login_failed"', 'ip', NULL, 'target', '{login,device_request,join_request}', NULL, NULL, 86400, 31, true, NULL, NULL, false, false, 86400, NULL),
	(22, '猜很多信箱', 'type = "login_failed"', 'network', NULL, 'target', '{login,device_request,join_request}', NULL, 64, 86400, 31, true, NULL, NULL, false, false, 86400, NULL),
	(23, '同一段網路換 IP 猜很多信箱', 'type = "login_failed"', 'network', NULL, 'target', '{login,device_request,join_request}', 24, 48, 86400, 101, true, NULL, NULL, false, false, 86400, NULL),
	(24, '掃描不存在的網址', 'kind = "request.miss"', 'ip', 'employee_no', 'path', NULL, NULL, NULL, 600, 21, true, NULL, NULL, false, false, 86400, NULL),
	(25, '掃描不存在的網址', 'kind = "request.miss"', 'network', 'employee_no', 'path', NULL, NULL, 64, 600, 21, true, NULL, NULL, false, false, 86400, NULL),
	(26, '攻擊工具 sqlmap', 'user_agent contains "sqlmap"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(27, '攻擊工具 Nikto', 'user_agent contains "nikto"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(28, '攻擊工具 Nuclei', 'user_agent contains "nuclei"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(29, '攻擊工具 masscan', 'user_agent contains "masscan"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(30, '攻擊工具 ZGrab', 'user_agent contains "zgrab"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(31, '攻擊工具 WPScan', 'user_agent contains "wpscan"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(32, '攻擊工具 Gobuster', 'user_agent contains "gobuster"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(33, '攻擊工具 feroxbuster', 'user_agent contains "feroxbuster"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(34, '攻擊工具 ffuf', 'user_agent contains "fuzz faster"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(35, '攻擊工具 Nmap', 'user_agent contains "nmap scripting engine"', 'ip', NULL, NULL, NULL, NULL, NULL, 900, 1, true, NULL, NULL, false, false, 86400, NULL),
	(36, '雲端機房的 IP 猜很多信箱', 'type = "login_failed" and from_cloud = true', 'ip', NULL, 'target', '{login,device_request,join_request}', NULL, NULL, 86400, 11, true, NULL, NULL, true, false, 86400, NULL),
	(37, '雲端機房的 IP 猜很多信箱', 'type = "login_failed" and from_cloud = true', 'network', NULL, 'target', '{login,device_request,join_request}', NULL, 64, 86400, 11, true, NULL, NULL, true, false, 86400, NULL),
	(38, '雲端機房的 IP 一直登入失敗', 'type = "login_failed" and from_cloud = true', 'ip', NULL, NULL, NULL, NULL, NULL, 1800, 21, true, NULL, NULL, true, false, 86400, NULL),
	(39, '雲端機房的 IP 一直登入失敗', 'type = "login_failed" and from_cloud = true', 'network', NULL, NULL, NULL, NULL, 64, 1800, 21, true, NULL, NULL, true, false, 86400, NULL),
	(40, '同一家雲端機房換 IP 猜很多信箱', 'type = "login_failed" and from_cloud = true', 'asn', NULL, 'target', '{login,device_request,join_request}', NULL, NULL, 86400, 51, true, 'ip', 2, true, false, 86400, NULL),
	(41, '同一家雲端機房一起送大量請求', 'type = "request" and kind != "asset" and from_cloud = true', 'asn', 'employee_no', NULL, NULL, NULL, NULL, 10, 301, true, 'ip', 11, true, false, 1800, NULL),
	(42, '新裝置打開保險箱', 'type = "vault_open" and new_device = true', 'account', 'device', NULL, NULL, NULL, NULL, 60, 1, false, NULL, NULL, false, false, 86400, 'account_vault_opened')
      ) AS v(id, title, condition, group_by, split_by, count_by, cleared_by, ipv4_prefix, ipv6_prefix, window_seconds, max_count, blocks, block_by, own_count, spares_used, new_device_only, hold_seconds, notice_code)
), retired AS (
    DELETE FROM detection_rule.detection_rule AS r WHERE r.id < 1000 AND r.id NOT IN (SELECT m.id FROM made AS m)
)
INSERT INTO detection_rule.detection_rule AS r (id, title, condition, group_by, split_by, count_by, cleared_by, ipv4_prefix, ipv6_prefix, window_seconds, max_count, blocks, block_by, own_count, spares_used, new_device_only, hold_seconds, notice_code)
SELECT m.id, m.title, m.condition, m.group_by, m.split_by, m.count_by, (m.cleared_by)::text[], (m.ipv4_prefix)::integer, (m.ipv6_prefix)::integer, m.window_seconds, m.max_count, m.blocks, m.block_by, (m.own_count)::integer, m.spares_used, m.new_device_only, m.hold_seconds, m.notice_code FROM made AS m
ON CONFLICT (id) DO UPDATE SET (title, condition, group_by, split_by, count_by, cleared_by, ipv4_prefix, ipv6_prefix, window_seconds, max_count, blocks, block_by, own_count, spares_used, new_device_only, hold_seconds, notice_code) = (EXCLUDED.title, EXCLUDED.condition, EXCLUDED.group_by, EXCLUDED.split_by, EXCLUDED.count_by, EXCLUDED.cleared_by, EXCLUDED.ipv4_prefix, EXCLUDED.ipv6_prefix, EXCLUDED.window_seconds, EXCLUDED.max_count, EXCLUDED.blocks, EXCLUDED.block_by, EXCLUDED.own_count, EXCLUDED.spares_used, EXCLUDED.new_device_only, EXCLUDED.hold_seconds, EXCLUDED.notice_code)
 WHERE (r.title, r.condition, r.group_by, r.split_by, r.count_by, r.cleared_by, r.ipv4_prefix, r.ipv6_prefix, r.window_seconds, r.max_count, r.blocks, r.block_by, r.own_count, r.spares_used, r.new_device_only, r.hold_seconds, r.notice_code) IS DISTINCT FROM (EXCLUDED.title, EXCLUDED.condition, EXCLUDED.group_by, EXCLUDED.split_by, EXCLUDED.count_by, EXCLUDED.cleared_by, EXCLUDED.ipv4_prefix, EXCLUDED.ipv6_prefix, EXCLUDED.window_seconds, EXCLUDED.max_count, EXCLUDED.blocks, EXCLUDED.block_by, EXCLUDED.own_count, EXCLUDED.spares_used, EXCLUDED.new_device_only, EXCLUDED.hold_seconds, EXCLUDED.notice_code);
