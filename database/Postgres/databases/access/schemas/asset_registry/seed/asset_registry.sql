-- 建好就要有的目錄：登入相關的公開端點、功能選單的每一項、每個畫面的按鈕；再跑一次只補上還沒有的那幾項（搬正式機時舊目錄搬完再跑一次）
INSERT INTO asset_registry.asset_registry (id, type, code, title, url, parent_code, icon, sort_order, short_title, is_pinned, is_active, is_public, created_at, updated_at) VALUES
	(31, 'endpoint', 'public-login', '登入頁', 'Authorize/Index', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(32, 'endpoint', 'public-login-password', '以密碼登入', 'Authorize/Login', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(33, 'endpoint', 'public-login-passkey-options', '通行金鑰登入的挑戰', 'Authorize/PasskeyOptions', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(34, 'endpoint', 'public-login-passkey', '以通行金鑰登入', 'Authorize/PasskeyLogin', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(35, 'endpoint', 'public-login-wait', '新裝置等核准', 'Authorize/Wait', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(36, 'endpoint', 'public-login-join', '用加入碼加入', 'Authorize/Join', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(37, 'endpoint', 'public-not-me', '通知信的「不是我」', 'Authorize/NotMe', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(38, 'endpoint', 'public-oauth-metadata', 'OAuth 授權伺服器說明', 'OAuth/Metadata', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(39, 'endpoint', 'public-oauth-resource', 'MCP 受保護資源說明', 'OAuth/Resource', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(40, 'endpoint', 'public-oauth-register', 'OAuth 註冊用戶端', 'OAuth/Register', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(41, 'endpoint', 'public-oauth-token', 'OAuth 換權杖', 'OAuth/Token', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 07:40:54.392452', '2026-10-21 07:40:54.392452'),
	(42, 'endpoint', 'public-share', '外部下載頁', 'Share/Index', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 09:37:34.366666', '2026-10-21 09:37:34.366666'),
	(43, 'endpoint', 'public-share-code', '外部下載：寄驗證碼', 'Share/Code', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 09:37:34.366666', '2026-10-21 09:37:34.366666'),
	(44, 'endpoint', 'public-share-verify', '外部下載：核對驗證碼', 'Share/Verify', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 09:37:34.366666', '2026-10-21 09:37:34.366666'),
	(45, 'endpoint', 'public-share-download', '外部下載：下載', 'Share/Download', NULL, NULL, NULL, NULL, false, true, true, '2026-10-21 09:37:34.366666', '2026-10-21 09:37:34.366666')
ON CONFLICT DO NOTHING;

SELECT pg_catalog.setval('asset_registry.asset_registry_id_seq', (SELECT max(id) FROM asset_registry.asset_registry), true);

INSERT INTO asset_registry.asset_registry (type, code, title, url, parent_code, icon, sort_order, short_title, is_pinned, is_active, is_public) VALUES
	('module', 'personal', '個人', NULL, NULL, 'user', 1, '個人', false, true, false),
	('page', 'personal-webmail', 'WebMail', 'WebMail/Index', 'personal', 'mail', 1, NULL, false, true, false),
	('page', 'personal-messenger', '通訊', 'Messenger/Index', 'personal', 'messages-square', 2, NULL, false, true, false),
	('module', 'manage', '管理', NULL, NULL, 'settings', 2, '管理', false, true, false),
	('page', 'manage-watch', '監控台', 'Watch/Index', 'manage', 'activity', 1, NULL, false, true, false),
	('group', 'manage-mail', '信件與信箱', NULL, 'manage', 'mail', 2, NULL, false, true, false),
	('page', 'manage-mail-letters', '信件', 'Mail/Index', 'manage-mail', NULL, 1, NULL, false, true, false),
	('page', 'manage-testmail', '註冊用信箱', 'TestMail/Index', 'manage-mail', NULL, 2, NULL, false, true, false),
	('group', 'manage-org', '組織與人員', NULL, 'manage', 'users', 3, NULL, false, true, false),
	('page', 'manage-org-people', '人員', 'Org/People', 'manage-org', NULL, 1, NULL, false, true, false),
	('page', 'manage-org-roles', '角色', 'Org/Roles', 'manage-org', NULL, 2, NULL, false, true, false),
	('page', 'manage-org-depts', '部門', 'Org/Depts', 'manage-org', NULL, 3, NULL, false, true, false),
	('page', 'manage-catalog', '目錄管理', 'Catalog/Index', 'manage', 'list', 4, NULL, false, true, false),
	('page', 'manage-ban', '黑名單', 'Block/Index', 'manage', 'ban', 5, NULL, false, true, false),
	('module', 'work', '工作', NULL, NULL, 'briefcase', 3, '工作', false, true, false),
	('group', 'work-pm', 'PM', NULL, 'work', 'clipboard-list', 1, NULL, false, true, false),
	('page', 'work-pm-customer', '客戶', 'Customer/Index', 'work-pm', NULL, 1, NULL, false, true, false),
	('page', 'work-pm-case', '案件', 'Pm/Index', 'work-pm', NULL, 2, NULL, false, true, false)
ON CONFLICT DO NOTHING;

-- 客戶打開的 Design：不用登入，認網址裡的代碼
INSERT INTO asset_registry.asset_registry (type, code, title, url, is_pinned, is_active, is_public) VALUES
	('endpoint', 'public-design', 'Design', 'Design/Index', false, true, true),
	('endpoint', 'public-design-top', 'Design：版本和確認', 'Design/Top', false, true, true),
	('endpoint', 'public-design-notes', 'Design：留言', 'Design/Notes', false, true, true),
	('endpoint', 'public-design-site', 'Design：一版的檔案', 'Design/Site', false, true, true),
	('endpoint', 'public-design-file', 'Design：留言的檔案', 'Design/File', false, true, true),
	('endpoint', 'public-design-write', 'Design：寫留言', 'Design/Write', false, true, true),
	('endpoint', 'public-design-drop', 'Design：刪除留言', 'Design/Drop', false, true, true),
	('endpoint', 'public-design-back', 'Design：復原刪除的留言', 'Design/Back', false, true, true),
	('endpoint', 'public-design-done', 'Design：改好了', 'Design/Done', false, true, true),
	('endpoint', 'public-design-agree', 'Design：確認這一版', 'Design/Agree', false, true, true)
ON CONFLICT DO NOTHING;

-- 每個畫面的按鈕：代號就是畫面送給站台的動作（add 是新增、edit 是修改）
INSERT INTO asset_registry.asset_registry (type, title, url, sort_order) VALUES
	('component', '新增', 'Customer/Index.add', 1),
	('component', '修改', 'Customer/Index.edit', 2),
	('component', '開新案件', 'Customer/Index.open', 3),
	('component', '刪除', 'Customer/Index.delete', 4),
	('component', '給客戶', 'Pm/Index.sample', 1),
	('component', '客戶已確認', 'Pm/Index.agree', 2),
	('component', '報價已給客戶', 'Pm/Index.quote', 3),
	('component', '追進度', 'Pm/Index.chase', 4),
	('component', '客戶的網址', 'Pm/Index.link', 5),
	('component', '退回上一階段', 'Pm/Index.back', 6),
	('component', '取消這張單', 'Pm/Index.cancel', 7),
	('component', '設定', 'Watch/Index.Settings', 1),
	('component', '重寄', 'Mail/Index.retry', 1),
	('component', '新增', 'TestMail/Index.add', 1),
	('component', '修改', 'TestMail/Index.edit', 2),
	('component', '刪除', 'TestMail/Index.delete', 3),
	('component', '新增', 'Block/Index.add', 1),
	('component', '修改', 'Block/Index.edit', 2),
	('component', '解除', 'Block/Index.lift', 3),
	('component', '新增', 'Org/People.add', 1),
	('component', '修改', 'Org/People.edit', 2),
	('component', '辦好', 'Org/People.ready', 3),
	('component', '發設定連結', 'Org/People.join', 4),
	('component', '更換密碼', 'Org/People.password', 5),
	('component', '停用', 'Org/People.suspend', 6),
	('component', '刪除', 'Org/People.delete', 7),
	('component', '新增', 'Org/Roles.add', 1),
	('component', '修改', 'Org/Roles.edit', 2),
	('component', '停用', 'Org/Roles.suspend', 3),
	('component', '刪除', 'Org/Roles.delete', 4),
	('component', '新增', 'Org/Depts.add', 1),
	('component', '修改', 'Org/Depts.edit', 2),
	('component', '停用', 'Org/Depts.suspend', 3),
	('component', '刪除', 'Org/Depts.delete', 4)
ON CONFLICT DO NOTHING;
