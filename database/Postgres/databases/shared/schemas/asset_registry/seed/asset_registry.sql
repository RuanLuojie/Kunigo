-- 預設目錄：登入公開端點、功能選單的每一項和每個畫面的按鈕；再跑一次只補這一版新多的，架站的人改過的、移除的不動；原本要放的目錄被移除了，就放在「目錄管理」那一層
INSERT INTO asset_registry.asset_registry (type, code, title, url, parent_code, icon, sort_order, short_title, is_pinned, is_active, is_public)
WITH offered AS MATERIALIZED (
SELECT v.*
  FROM (VALUES
	('module', 'personal', '個人', NULL, NULL, 'user', 1, '個人', false, true, false),
	('page', 'personal-webmail', 'WebMail', 'WebMail/Index', 'personal', 'mail', 1, NULL, false, true, false),
	('page', 'personal-messenger', '通訊', 'Messenger/Index', 'personal', 'messages-square', 2, NULL, false, true, false),
	('module', 'manage', '管理', NULL, NULL, 'settings', 2, '管理', false, true, false),
	('page', 'manage-watch', '監控台', 'Watch/Index', 'manage', 'activity', 1, NULL, false, true, false),
	('group', 'manage-mail', '信件與信箱', NULL, 'manage', 'mail', 2, NULL, false, true, false),
	('page', 'manage-mail-letters', '信件', 'Mail/Index', 'manage-mail', NULL, 1, NULL, false, true, false),
	('page', 'manage-testmail', '註冊用信箱', 'TestMail/Index', 'manage-mail', NULL, 2, NULL, false, true, false),
	('page', 'manage-mail-templates', '信件範本', 'MailTemplate/Index', 'manage-mail', NULL, 3, NULL, false, true, false),
	('group', 'manage-org', '組織與人員', NULL, 'manage', 'users', 3, NULL, false, true, false),
	('page', 'manage-org-people', '人員', 'Org/People', 'manage-org', NULL, 1, NULL, false, true, false),
	('page', 'manage-org-roles', '角色', 'Org/Roles', 'manage-org', NULL, 2, NULL, false, true, false),
	('page', 'manage-org-depts', '部門', 'Org/Depts', 'manage-org', NULL, 3, NULL, false, true, false),
	('page', 'manage-catalog', '目錄管理', 'Catalog/Index', 'manage', 'list', 4, NULL, false, true, false),
	('page', 'manage-ban', '黑名單', 'Block/Index', 'manage', 'ban', 5, NULL, false, true, false),
	('module', 'work', '工作', NULL, NULL, 'briefcase', 3, '工作', false, true, false),
	('group', 'work-pm', 'PM', NULL, 'work', 'clipboard-list', 1, NULL, false, true, false),
	('page', 'work-pm-customer', '客戶', 'Customer/Index', 'work-pm', NULL, 1, NULL, false, true, false),
	('page', 'work-pm-case', '案件', 'Pm/Index', 'work-pm', NULL, 2, NULL, false, true, false),
	('page', 'work-pm-contract', '合約範本', 'Contract/Index', 'work-pm', NULL, 3, NULL, false, true, false)) AS v(type, code, title, url, parent_code, icon, sort_order, short_title, is_pinned, is_active, is_public)
 WHERE update.offer('asset', v.code)
)
SELECT o.type, o.code, o.title, o.url,
       CASE WHEN o.parent_code IS NULL OR EXISTS (SELECT 1 FROM offered AS a WHERE a.code = o.parent_code) OR EXISTS (SELECT 1 FROM asset_registry.asset_registry AS a WHERE a.code = o.parent_code) THEN o.parent_code
            ELSE (SELECT a.parent_code FROM asset_registry.asset_registry AS a WHERE a.type = 'page' AND a.url = 'Catalog/Index') END,
       o.icon, o.sort_order, o.short_title, o.is_pinned, o.is_active, o.is_public
  FROM offered AS o
ON CONFLICT DO NOTHING;

INSERT INTO asset_registry.asset_registry (type, code, title, url, is_pinned, is_active, is_public)
SELECT v.*
  FROM (VALUES
	('endpoint', 'public-login', '登入頁：開啟頁面', 'Authorize/Index', false, true, true),
	('endpoint', 'public-login-password', '登入頁：密碼登入（含成功與失敗）', 'Authorize/Login', false, true, true),
	('endpoint', 'public-not-me', '登入頁：開啟安全信確認頁面', 'Authorize/NotMe', false, true, true),
	('endpoint', 'public-style-image', '站台樣式：讀取圖片', 'SiteStyle/Image', false, true, true),
	('endpoint', 'public-style-manifest', '站台樣式：讀取手機桌面設定', 'SiteStyle/Manifest', false, true, true),
	('endpoint', 'public-address', '站台網址：開啟頁面', 'Address/Index', false, true, true),
	('endpoint', 'public-address-walk', '站台網址：檢查網域', 'Address/Walk', false, true, true),
	('endpoint', 'public-address-allow', '站台網址：檢查網域前置請求', 'Address/Allow', false, true, true),
	('endpoint', 'public-design', '樣品確認：開啟頁面', 'Design/Index', false, true, true),
	('endpoint', 'public-design-top', '樣品確認：查詢版本與確認狀態', 'Design/Top', false, true, true),
	('endpoint', 'public-design-notes', '樣品確認：查詢留言', 'Design/Notes', false, true, true),
	('endpoint', 'public-design-site', '樣品確認：讀取樣品檔案', 'Design/Site', false, true, true),
	('endpoint', 'public-design-file', '樣品確認：下載附件', 'Design/File', false, true, true),
	('endpoint', 'public-design-note', '樣品確認：新增留言', 'Design/Note', false, true, true),
	('endpoint', 'public-design-reply', '樣品確認：回覆留言', 'Design/Reply', false, true, true),
	('endpoint', 'public-design-edit', '樣品確認：修改留言', 'Design/Edit', false, true, true),
	('endpoint', 'public-design-drop', '樣品確認：刪除留言', 'Design/Drop', false, true, true),
	('endpoint', 'public-design-back', '樣品確認：復原刪除留言', 'Design/Back', false, true, true),
	('endpoint', 'public-design-done', '樣品確認：標記留言完成', 'Design/Done', false, true, true),
	('endpoint', 'public-design-undone', '樣品確認：取消留言完成', 'Design/Undone', false, true, true),
	('endpoint', 'public-design-agree', '樣品確認：確認樣品', 'Design/Agree', false, true, true),
	('endpoint', 'public-design-cancel', '樣品確認：取消確認樣品', 'Design/Cancel', false, true, true),
	('endpoint', 'public-design-quote', '樣品確認：開啟報價單', 'Design/Quote', false, true, true),
	('endpoint', 'public-design-apply', '樣品確認：送出申請', 'Design/Apply', false, true, true)) AS v(type, code, title, url, is_pinned, is_active, is_public)
 WHERE update.offer('asset', v.code)
ON CONFLICT DO NOTHING;

INSERT INTO asset_registry.asset_registry (type, title, url, sort_order, acts)
SELECT v.type, v.title, v.url, v.sort_order, v.acts::text[]
  FROM (VALUES
	('component', '新增', 'Customer/Index.add', 1, NULL),
	('component', '修改', 'Customer/Index.edit', 2, NULL),
	('component', '開新案件', 'Customer/Index.open', 3, '{saveopen}'),
	('component', '刪除', 'Customer/Index.delete', 4, '{restore}'),
	('component', '給客戶', 'Pm/Index.sample', 1, NULL),
	('component', '客戶已確認', 'Pm/Index.agree', 2, NULL),
	('component', '開報價單', 'Pm/Index.quotation', 3, '{quotes,sheet,drop,contract}'),
	('component', '報價已給客戶', 'Pm/Index.quote', 4, NULL),
	('component', '追進度', 'Pm/Index.chase', 5, NULL),
	('component', '退回上一階段', 'Pm/Index.back', 6, '{restore}'),
	('component', '取消這張單', 'Pm/Index.cancel', 7, NULL),
	('component', '客戶的網址', 'Pm/Index.link', 8, '{stop,renew}'),
	('component', '新增', 'Contract/Index.add', 1, NULL),
	('component', '修改', 'Contract/Index.edit', 2, NULL),
	('component', '刪除', 'Contract/Index.delete', 3, '{restore}'),
	('component', '設定', 'Watch/Index.Settings', 1, NULL),
	('component', '重寄', 'Mail/Index.retry', 1, NULL),
	('component', '修改', 'MailTemplate/Index.edit', 1, '{save,picture}'),
	('component', '寄一封給自己', 'MailTemplate/Index.test', 2, NULL),
	('component', '新增', 'TestMail/Index.add', 1, NULL),
	('component', '修改', 'TestMail/Index.edit', 2, NULL),
	('component', '刪除', 'TestMail/Index.delete', 3, '{restore}'),
	('component', '新增', 'Block/Index.add', 1, NULL),
	('component', '修改', 'Block/Index.edit', 2, NULL),
	('component', '解除', 'Block/Index.lift', 3, '{restore}'),
	('component', '新增', 'Org/People.add', 1, NULL),
	('component', '修改', 'Org/People.edit', 2, NULL),
	('component', '辦好', 'Org/People.ready', 3, '{saveready}'),
	('component', '發設定連結', 'Org/People.join', 4, NULL),
	('component', '更換密碼', 'Org/People.password', 5, NULL),
	('component', '停用', 'Org/People.suspend', 6, NULL),
	('component', '刪除', 'Org/People.delete', 7, '{restore}'),
	('component', '新增', 'Org/Roles.add', 1, NULL),
	('component', '修改', 'Org/Roles.edit', 2, '{Catalog.give,Catalog.take}'),
	('component', '停用', 'Org/Roles.suspend', 3, NULL),
	('component', '刪除', 'Org/Roles.delete', 4, '{restore}'),
	('component', '新增', 'Org/Depts.add', 1, NULL),
	('component', '修改', 'Org/Depts.edit', 2, NULL),
	('component', '停用', 'Org/Depts.suspend', 3, NULL),
	('component', '刪除', 'Org/Depts.delete', 4, '{restore}')) AS v(type, title, url, sort_order, acts)
 WHERE update.offer('asset', v.url)
ON CONFLICT DO NOTHING;
