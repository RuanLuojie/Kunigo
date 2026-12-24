-- 案件的階段：走到哪裡算哪一個階段、能做什麼、退回哪裡，一個階段一列；多一個階段就多一列
INSERT INTO pm.pm (type, body, name, size, rule)
SELECT 'stage', v.body, v.name, v.size, v.rule::jsonb
  FROM (VALUES
	('confirm', '確認中', 10, '{"acts": ["cancel"]}'),
	('ready', '樣品好了', 20, '{"when": "put", "back": "sample", "first": "confirm", "acts": ["back", "sample", "answer", "cancel"]}'),
	('sample', '已給樣品', 30, '{"when": "sample", "back": "ready", "acts": ["back", "agree", "answer", "cancel"]}'),
	('agreed', '客戶確認了', 40, '{"when": "agree", "back": "sample", "acts": ["back", "answer", "sheet", "quote", "cancel"]}'),
	('quoted', '已報價', 50, '{"when": "quote", "back": "agreed", "acts": ["back", "sheet", "quote", "apply", "cancel"]}'),
	('order', '訂單', 60, '{"when": "order", "acts": ["chase", "cancel"]}'),
	('cancelled', '已取消', 70, '{"when": "cancel", "back": "", "acts": ["back"]}')) AS v(body, name, size, rule)
 WHERE NOT EXISTS (SELECT 1 FROM pm.pm AS s WHERE s.type = 'stage');
