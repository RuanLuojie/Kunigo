-- 停用的種類：停用、刪除各一列；多一種停用就多一列
INSERT INTO principal.principal (type, code, name, rule)
SELECT 'stop', v.code, v.name, v.rule::jsonb
  FROM (VALUES
	('suspend', '停用', '{"state": "suspended", "mail": "account_disabled", "icon": "ban", "warn": {"user": "每一台裝置馬上登出、不能再登入，會寄一封停用通知信到本人信箱；不能恢復", "role": "它給的功能不再算；不能恢復", "organization": "它給的功能不再算；不能恢復"}}'),
	('delete', '刪除', '{"state": "deleted", "mail": "account_deleted", "icon": "trash", "warn": {"user": "每一台裝置馬上登出、不能再登入，會寄一封刪除通知信到本人信箱；不能恢復"}}')) AS v(code, name, rule)
 WHERE update.offer('stop', v.code)
ON CONFLICT DO NOTHING;
