-- 一開始的偵測規則；之後由管理頁改
INSERT INTO detection_rule.detection_rule (id, type, title, event_type, field, pattern, group_by, ipv4_prefix, ipv6_prefix, window_seconds, max_count, new_device_seconds, new_country_seconds, blocks, hold_seconds, notice_code) VALUES
	(1, 'content', '路徑穿越', 'request', 'path', '../', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(2, 'content', '多重編碼', 'request', 'path', '%25', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(3, 'content', '空字元', 'request', 'query', '%00', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(4, 'content', '注入', 'request', 'query', '<script', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(5, 'content', '注入', 'request', 'query', 'union select', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(6, 'content', '掃描', 'request', 'path', '.php', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(7, 'content', '掃描', 'request', 'path', '/.env', 'ip', NULL, NULL, NULL, NULL, NULL, NULL, true, 86400, NULL),
	(8, 'count', '同一來源大量請求', 'request', NULL, NULL, 'ip', NULL, NULL, 60, 120, NULL, NULL, true, 60, NULL),
	(9, 'count', '同一網段大量請求', 'request', NULL, NULL, 'network', 24, 48, 60, 120, NULL, NULL, true, 60, NULL),
	(10, 'count', '同一來源大量登入失敗', 'login_failed', NULL, NULL, 'ip', NULL, NULL, 1800, 9, NULL, NULL, true, 1800, NULL),
	(11, 'count', '同一信箱被猜', 'login_failed', NULL, NULL, 'target', NULL, NULL, 1800, 9, NULL, NULL, true, 1800, NULL),
	(12, 'count', '陌生裝置連續打錯密碼', 'login_failed', NULL, NULL, 'account', NULL, NULL, 900, 4, 3600, NULL, false, NULL, 'account_login_warning'),
	(13, 'count', '新裝置要求加入', 'device_request', NULL, NULL, 'account', NULL, NULL, 60, 0, NULL, NULL, false, NULL, 'account_device_request'),
	(14, 'count', '新裝置用加入碼或設定連結加入', 'device_join', NULL, NULL, 'account', NULL, NULL, 60, 0, NULL, NULL, false, NULL, 'account_device_added'),
	(15, 'count', '新裝置被核准加入', 'device_add', NULL, NULL, 'account', NULL, NULL, 60, 0, NULL, NULL, false, NULL, 'account_device_added'),
	(16, 'count', '登出所有裝置', 'logout_all', NULL, NULL, 'account', NULL, NULL, 60, 0, NULL, NULL, false, NULL, 'account_logout_all'),
	(17, 'count', '新國家登入', 'login', NULL, NULL, 'account', NULL, NULL, 60, 0, NULL, 86400, false, NULL, 'account_new_country');

SELECT pg_catalog.setval('detection_rule.detection_rule_id_seq', 17, true);
