INSERT INTO message_template.message_template (code, channel, title, is_active, template_id, sender, created_at, updated_at) VALUES
	('account_welcome', 'email', 'Kunigo：您的帳號已開通', 't', 'a14b558e-e621-47f1-ae5e-65cb17bd7b70', NULL, '2026-11-04 03:50:40.586738+00', '2026-11-04 03:50:40.586738+00'),
	('account_disabled', 'email', 'Kunigo：您的帳號已停用', 't', '3fc45e68-e0c2-4259-a704-68dc1cf744b3', NULL, '2026-11-04 03:50:40.586738+00', '2026-11-04 03:50:40.586738+00'),
	('account_deleted', 'email', 'Kunigo：您的帳號已刪除', 't', '3fc45e68-e0c2-4259-a704-68dc1cf744b3', NULL, '2026-11-04 03:50:40.586738+00', '2026-11-04 03:50:40.586738+00'),
	('password_renewed', 'email', '{{{company}}}：您的登入密碼已換新', 't', '1e691dd0-6fb4-45bb-8a69-de356ee9b35e', NULL, '2026-12-09 16:00:00+00', '2026-12-09 16:00:00+00'),
	('vault_breach', 'email', 'Kunigo 安全提醒：您有密碼出現在外洩資料中', 't', 'a66ad73e-5d6e-420e-a3ba-b8131fffa5c3', NULL, '2026-10-14 09:37:42.496696+00', '2026-11-03 12:25:10.073094+00');
