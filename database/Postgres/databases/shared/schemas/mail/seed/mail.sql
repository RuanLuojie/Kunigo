-- 預設信件匣：每個人的 WebMail 左邊都有的信件匣，多一個就加一列；是 Kunigo 的，不能改，所以更新 Kunigo 時整列換成新的
INSERT INTO mail.mail (id, type, box, subject, headers)
SELECT md5('mail.box.' || b.box)::uuid, 'box', b.box, b.name,
       jsonb_build_object('position', b.position, 'icon', b.icon, 'blank', b.blank, 'who', b.who, 'count', b.count, 'read_all', b.read_all, 'movable', b.movable)
  FROM (VALUES
	('inbox', '收件匣', 1, 'inbox', '收件匣沒有信', '寄件者', 'unread', true, true),
	('drafts', '草稿', 2, 'pencil-line', '沒有草稿', '收件者', 'total', false, false),
	('sent', '寄件備份', 3, 'send', '還沒有寄出的信', '收件者', 'none', false, true),
	('deleted', '刪除的郵件', 4, 'trash-2', '沒有刪除的信', '寄件者', 'unread', false, true),
	('junk', '垃圾郵件', 5, 'shield-alert', '沒有垃圾郵件', '寄件者', 'total', true, true)) AS b(box, name, position, icon, blank, who, count, read_all, movable)
ON CONFLICT (box) WHERE type = 'box' DO UPDATE SET (subject, headers) = (EXCLUDED.subject, EXCLUDED.headers);

-- 預設分類：信能加的分類，多一種就加一列，代號是它的顏色（WebMail.css 的 .wm-tag）；是 Kunigo 的，不能改，所以更新 Kunigo 時整列換成新的
INSERT INTO mail.mail (id, type, outcome, subject, headers)
SELECT md5('mail.label.' || l.code)::uuid, 'label', l.code, l.name, jsonb_build_object('position', l.position)
  FROM (VALUES
	('red', '紅色類別', 1),
	('orange', '橘色類別', 2),
	('yellow', '黃色類別', 3),
	('green', '綠色類別', 4),
	('blue', '藍色類別', 5),
	('purple', '紫色類別', 6)) AS l(code, name, position)
ON CONFLICT (outcome) WHERE type = 'label' DO UPDATE SET (subject, headers) = (EXCLUDED.subject, EXCLUDED.headers);
