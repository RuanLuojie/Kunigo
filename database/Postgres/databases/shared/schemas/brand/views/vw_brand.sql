-- 公司資料：寄信和畫面用的那一列（編號最小的那一列），給站台和寄信讀
CREATE VIEW brand.vw_brand WITH (security_invoker = true) AS
SELECT b.id,
       b.name,
       b.domain,
       b.support_email,
       b.sender,
       b.site,
       b.time_zone,
       b.created_at,
       b.updated_at,
       b.idle_minutes,
       public.undo_seconds() AS undo_seconds
  FROM brand.brand AS b
 WHERE b.id = (SELECT min(f.id) FROM brand.brand AS f);

COMMENT ON VIEW brand.vw_brand IS '公司資料：寄信和畫面用的那一列（編號最小的那一列）；還沒建是零列。';

COMMENT ON COLUMN brand.vw_brand.id IS '那一列公司資料的編號。';

COMMENT ON COLUMN brand.vw_brand.name IS '公司名稱。';

COMMENT ON COLUMN brand.vw_brand.domain IS '公司網域（小寫）；新增人員時公司信箱 @ 後面用它。';

COMMENT ON COLUMN brand.vw_brand.support_email IS '客服信箱。';

COMMENT ON COLUMN brand.vw_brand.sender IS '通知信的寄件人。';

COMMENT ON COLUMN brand.vw_brand.site IS '站台網址。';

COMMENT ON COLUMN brand.vw_brand.time_zone IS '時區，IANA 的名字，例 Asia/Taipei。';

COMMENT ON COLUMN brand.vw_brand.created_at IS '建立時刻。';

COMMENT ON COLUMN brand.vw_brand.updated_at IS '上次修改的時刻。';

COMMENT ON COLUMN brand.vw_brand.idle_minutes IS '登入著的裝置幾分鐘沒有人操作就登出。';

COMMENT ON COLUMN brand.vw_brand.undo_seconds IS '能復原的事，畫面上「復原」留幾秒（public.undo_seconds）。';

GRANT SELECT ON brand.vw_brand TO kunigo, mailjob, edgejob;
