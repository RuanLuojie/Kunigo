\encoding UTF8
-- 訊息的編碼：檔案照 UTF-8 讀，訊息照開視窗那台電腦的編碼送，繁體中文的 Windows 也看得懂；每連一次資料庫執行一次，window 是開視窗時的 :ENCODING，一個視窗只記一次
SELECT set_config('app.screen', CASE WHEN :'window' IN ('BIG5', 'GBK', 'GB18030') THEN :'window' ELSE 'UTF8' END, false) AS screen \gset
