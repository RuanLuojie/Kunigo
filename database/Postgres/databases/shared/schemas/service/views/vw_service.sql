-- 服務設定的卡片：一個服務一張，現在怎麼樣、按鈕按了做什麼
CREATE VIEW service.vw_service WITH (security_invoker = true) AS
WITH sender AS MATERIALIZED (
    SELECT s.id, (s.type)::text AS kind, COALESCE(NULLIF((s.name)::text, ''), CASE s.type WHEN 'smtp' THEN 'SMTP' ELSE 'Resend' END) AS name, s.is_active, s.link, s.link_reason,
           row_number() OVER (ORDER BY s.position, s.id) AS place,
           (CASE WHEN NOT s.is_active THEN '，停用'
                 WHEN count(*) FILTER (WHERE s.state = 'on') OVER (ORDER BY s.position, s.id) = 1 THEN '，最先使用'
                 ELSE '，前面的寄不出去時使用' END) AS turn
      FROM sender.vw_sender AS s
), card AS (
    SELECT 'sender-' || s.id AS code, 'mail' AS page, s.kind AS logo, s.id AS sender_id, s.place AS position, s.name,
           (CASE WHEN s.link = 'none' THEN 'none' WHEN s.link = 'refused' THEN 'refused' WHEN s.is_active THEN 'on' ELSE 'off' END) AS state,
           (CASE WHEN s.link = 'none' THEN '未連接' WHEN s.link = 'refused' THEN '要重新連接：' || COALESCE(s.link_reason, 'Resend 收回了授權')
                 WHEN s.kind = 'smtp' AND NOT s.is_active THEN '停用'
                 ELSE CASE s.kind WHEN 'smtp' THEN '啟用中' ELSE '已連接' END || s.turn END) AS state_text,
           (CASE WHEN s.link IN ('none', 'refused') THEN 'connect' ELSE 'open' END) AS act, '編輯' AS open_text
      FROM sender AS s
    UNION ALL
    SELECT k.kind, 'mail', k.kind, NULL, 1000 + k.place, k.name, 'none', k.state_text, k.act, '設定'
      FROM (VALUES ('resend', 1, 'Resend', '未連接', 'connect'), ('smtp', 2, 'SMTP', '還沒設定', 'open')) AS k(kind, place, name, state_text, act)
     WHERE NOT EXISTS (SELECT 1 FROM sender AS s WHERE s.kind = k.kind)
    UNION ALL
    SELECT 'cloudflare', 'cf', 'cloudflare', NULL, 2001, c.name,
           CASE WHEN c.link = 'on' AND NOT c.is_active THEN 'off' ELSE c.link END,
           CASE c.link WHEN 'none' THEN '未連接' WHEN 'refused' THEN '要重新連接：' || c.link_reason ELSE CASE WHEN c.is_active THEN '已連接 ' || c.cf_account_name ELSE '停用' END END,
           CASE c.link WHEN 'on' THEN 'open' ELSE 'connect' END, '編輯'
      FROM connection.vw_connection AS c WHERE (c.type)::text = 'cloudflare'
    UNION ALL
    SELECT 'firewall', 'rules', 'firewall', NULL, 2002, '防火牆', CASE WHEN count(*) > 0 THEN 'on' ELSE 'off' END, count(*) || ' 條規則擋著', 'open', '查看'
      FROM detection_rule.vw_detection_rule AS r WHERE r.blocks
    UNION ALL
    SELECT 'company', 'company', 'company', NULL, 2003, '公司', CASE WHEN count(b.id) > 0 THEN 'on' ELSE 'none' END, COALESCE(max(b.name), '還沒設定'), 'open', CASE WHEN count(b.id) > 0 THEN '編輯' ELSE '設定' END
      FROM brand.vw_brand AS b
    UNION ALL
    SELECT 'style', 'style', 'style', NULL, 2004, '站台樣式', 'on', s.title, 'open', '編輯'
      FROM site_style.vw_site_style AS s WHERE s.type = 'style'
    UNION ALL
    SELECT 'update', 'https://github.com/RuanLuojie/Kunigo/releases', 'update', NULL, 2005, '更新', 'on', current_setting('app.version'), 'visit', '查看'
)
SELECT (c.code)::text AS code, c.page, c.logo, c.sender_id, (c.position)::integer AS position, (c.name)::text AS name, c.state, c.state_text, c.act,
       CASE c.act WHEN 'connect' THEN '連接' ELSE c.open_text END AS act_text
  FROM card AS c
 ORDER BY c.position;

COMMENT ON VIEW service.vw_service IS '監控台「設定」的卡片，一個服務一列，照 position 由小到大排；還沒有的寄件服務種類也有一列。';

COMMENT ON COLUMN service.vw_service.code IS '哪一張：sender-<寄件服務的編號>；還沒有寄件服務的種類是 resend、smtp；cloudflare、firewall、company、style、update。';

COMMENT ON COLUMN service.vw_service.page IS '打開後是哪一種內容：mail＝寄件服務；cf＝Cloudflare；rules＝防火牆；company＝公司資料；style＝站台樣式；act 是 visit 時是要打開的網址。';

COMMENT ON COLUMN service.vw_service.logo IS '用哪一個標誌：resend、smtp、cloudflare、firewall、company、style、update。';

COMMENT ON COLUMN service.vw_service.sender_id IS '是哪一個寄件服務；其他的是空的。';

COMMENT ON COLUMN service.vw_service.state IS 'on＝用得到；off＝停用；none＝還沒連接、還沒設定；refused＝要管理員處理，例：重新連接。';

COMMENT ON COLUMN service.vw_service.state_text IS '現在的狀態，畫面上的字。';

COMMENT ON COLUMN service.vw_service.act IS '按鈕按了做什麼：connect＝到對方的網站連接；open＝打開它的內容；visit＝在新分頁打開 page 那個網址。';

COMMENT ON COLUMN service.vw_service.act_text IS '按鈕上的字。';

GRANT SELECT ON service.vw_service TO kunigo;
