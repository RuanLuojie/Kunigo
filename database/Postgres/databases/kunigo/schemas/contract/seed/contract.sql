-- 範本可用欄位：寫 {{名稱}} 系統就換上內容，一個欄位一列；多一個欄位就多一列
INSERT INTO contract.contract (type, name, fields)
SELECT 'field', v.name, jsonb_build_object('kind', v.kind, 'from', v.source)
  FROM (VALUES
	('公司名稱', 'whole', 'brand.name'),
	('客戶名稱', 'whole', 'case.customer'),
	('聯絡人', 'whole', 'case.contact'),
	('電話', 'whole', 'customer.phone'),
	('信箱', 'whole', 'customer.email'),
	('案件編號', 'whole', 'case.no'),
	('案件名稱', 'whole', 'case.subject'),
	('報價單編號', 'whole', 'sheet.quote_no'),
	('報價日期', 'whole', 'sheet.given_date'),
	('有效期限', 'whole', 'sheet.valid_text'),
	('訂單編號', 'whole', 'order.request_no'),
	('訂單日期', 'whole', 'order.date'),
	('合計', 'whole', 'sheet.total_text'),
	('負責人', 'whole', 'manager.name'),
	('項次', 'each', 'no'),
	('項目', 'each', 'name'),
	('數量', 'each', 'quantity_text'),
	('單價', 'each', 'price_text'),
	('小計', 'each', 'amount_text')) AS v(name, kind, source)
 WHERE NOT EXISTS (SELECT 1 FROM contract.contract AS f WHERE f.type = 'field');

-- 通用範例：一開始就有的一份合約範本，讓新的站台從報價到合約照著走得完
WITH made AS (
    INSERT INTO contract.contract (type, name) SELECT 'template', '通用範例' WHERE NOT EXISTS (SELECT 1 FROM contract.contract AS t WHERE t.type = 'template') RETURNING id
)
INSERT INTO contract.contract (type, parent_id, name, fields, content)
SELECT 'file', made.id, '通用範例.docx',
       '[{"name":"案件名稱","in_row":false,"broken":false},{"name":"訂單編號","in_row":true,"broken":false},{"name":"訂單日期","in_row":true,"broken":false},{"name":"客戶名稱","in_row":true,"broken":false},{"name":"客戶填：統一編號","in_row":true,"broken":false},{"name":"客戶填：公司地址","in_row":true,"broken":false},{"name":"聯絡人","in_row":true,"broken":false},{"name":"電話","in_row":true,"broken":false},{"name":"信箱","in_row":true,"broken":false},{"name":"公司名稱","in_row":true,"broken":false},{"name":"負責人","in_row":true,"broken":false},{"name":"報價單編號","in_row":false,"broken":false},{"name":"報價日期","in_row":false,"broken":false},{"name":"項次","in_row":true,"broken":false},{"name":"項目","in_row":true,"broken":false},{"name":"數量","in_row":true,"broken":false},{"name":"單價","in_row":true,"broken":false},{"name":"小計","in_row":true,"broken":false},{"name":"合計","in_row":false,"broken":false},{"name":"客戶名稱","in_row":true,"broken":false},{"name":"公司名稱","in_row":true,"broken":false},{"name":"客戶填：簽約人姓名","in_row":true,"broken":false},{"name":"公司名稱","in_row":false,"broken":false},{"name":"訂單編號","in_row":false,"broken":false}]'::jsonb,
       decode('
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
AAAAAAYABgB+AQAABg0AAAAA
', 'base64')
  FROM made;
