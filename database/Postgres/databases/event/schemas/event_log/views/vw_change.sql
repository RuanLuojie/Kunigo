-- 站台畫面上的紀錄：event_log 裡 type 是 change 的每一列，攤成畫面上的一行（什麼時候、誰、做了什麼、哪一筆、改了哪些欄位）
CREATE VIEW event_log.vw_change WITH (security_invoker = true) AS
SELECT e.id,
       ((e.message)::jsonb ->> 'page')::character varying(40) AS page,
       ((e.message)::jsonb ->> 'no')::character varying(64) AS target_no,
       (e.target)::character varying(255) AS target_name,
       e.employee_no AS actor_no,
       p.name AS actor_name,
       ((e.message)::jsonb ->> 'action')::character varying(20) AS action,
       (CASE (e.message)::jsonb ->> 'action' WHEN 'create' THEN '新增' WHEN 'update' THEN '修改' WHEN 'delete' THEN '刪除' WHEN 'restore' THEN '復原' WHEN 'retry' THEN '重寄' WHEN 'open' THEN '開新案件' WHEN 'sample' THEN '給客戶' WHEN 'quote' THEN '報價已給客戶' WHEN 'chase' THEN '追進度' WHEN 'send' THEN '提案' WHEN 'skip' THEN '略過' WHEN 'lift' THEN '解除' WHEN 'agree' THEN '客戶已確認' WHEN 'stop' THEN '停用網址' WHEN 'renew' THEN '重新產生網址' END)::character varying(20) AS action_name,
       (COALESCE((e.message)::jsonb -> 'changes', '[]'::jsonb))::text AS changes,
       e.created_at,
       to_char(e.created_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI') AS created_text
  FROM event_log.event_log AS e
  LEFT JOIN principal.vw_principal AS p ON (p.type)::text = 'user' AND (p.employee_no)::text = (e.employee_no)::text
 WHERE (e.type)::text = 'change';

COMMENT ON VIEW event_log.vw_change IS '站台畫面上的紀錄：誰在什麼時候對哪一頁的哪一筆做了什麼（event_log 的 change）。';
COMMENT ON COLUMN event_log.vw_change.id IS '這一筆紀錄的編號；新的比較大。';
COMMENT ON COLUMN event_log.vw_change.page IS '哪一頁的紀錄：mailbox＝註冊用信箱；service＝監控台的設定；mail＝信件；customer＝客戶；pm＝案件；block＝黑名單；catalog＝目錄管理。';
COMMENT ON COLUMN event_log.vw_change.target_no IS '改的是哪一筆：那一筆在那一頁的編號。';
COMMENT ON COLUMN event_log.vw_change.target_name IS '改的是哪一筆：那一筆當時的名稱。';
COMMENT ON COLUMN event_log.vw_change.actor_no IS '誰做的：人員的 AD。';
COMMENT ON COLUMN event_log.vw_change.actor_name IS '誰做的：他現在的姓名。';
COMMENT ON COLUMN event_log.vw_change.action IS 'create＝新增；update＝修改；delete＝刪除；restore＝復原；retry＝重寄；open＝開新案件；sample＝給客戶；quote＝報價已給客戶；chase＝追進度；send＝提案；skip＝略過；lift＝解除；agree＝客戶已確認；stop＝停用網址；renew＝重新產生網址。';
COMMENT ON COLUMN event_log.vw_change.action_name IS '做了什麼，畫面上顯示的字：新增、修改、刪除、復原、重寄、開新案件、給客戶、報價已給客戶、追進度、提案、略過、解除、客戶已確認、停用網址、重新產生網址。';
COMMENT ON COLUMN event_log.vw_change.changes IS '改了哪些欄位，JSON 陣列的文字，一個欄位一項：name 是欄位名稱，from 是舊值，to 是新值；密碼、金鑰、權杖不寫值，to 寫「已更換」。';
COMMENT ON COLUMN event_log.vw_change.created_at IS '什麼時候做的。';
COMMENT ON COLUMN event_log.vw_change.created_text IS '什麼時候做的，台北時間，2026-12-14 14:30 的格式。';

GRANT SELECT ON event_log.vw_change TO kunigo;
