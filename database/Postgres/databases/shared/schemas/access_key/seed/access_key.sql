-- 開始使用的網址上的代碼：建庫時產生一個，建好公司和第一位管理員後不能再用
INSERT INTO access_key.access_key (type) SELECT 'start' WHERE NOT EXISTS (SELECT 1 FROM access_key.access_key AS k WHERE k.type = 'start');
