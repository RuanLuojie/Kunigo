-- 發生過的事：event_log 全部欄位；改動（change）多攤出畫面上的紀錄要的幾欄
CREATE VIEW event_log.vw_event_log WITH (security_invoker = true) AS
 SELECT e.*,
    (c.message ->> 'page')::character varying(40) AS page,
    (c.message ->> 'no')::character varying(64) AS target_no,
    (CASE WHEN c.message IS NOT NULL THEN e.target END)::character varying(255) AS target_name,
    (CASE WHEN c.message IS NOT NULL THEN e.employee_no END)::character varying(40) AS actor_no,
    (w.name)::character varying(100) AS actor_name,
    (CASE WHEN c.message IS NOT NULL THEN COALESCE(w.name, e.employee_no, '—') END)::text AS actor_text,
    (CASE WHEN c.message IS NOT NULL THEN COALESCE(e.device_name || COALESCE('，' || to_char(access_key.joined_at((e.device)::text) AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') || ' 加入', ''), '—') END)::text AS device_text,
    (c.message ->> 'action')::character varying(20) AS action,
    (CASE c.message ->> 'action' WHEN 'create' THEN '新增' WHEN 'update' THEN '修改' WHEN 'delete' THEN '刪除' WHEN 'restore' THEN '復原' WHEN 'retry' THEN '重寄' WHEN 'open' THEN '開新案件' WHEN 'sample' THEN '給客戶' WHEN 'quote' THEN '報價已給客戶' WHEN 'quote_insert' THEN '開報價單' WHEN 'quote_update' THEN '改報價單' WHEN 'quote_delete' THEN '刪報價單' WHEN 'chase' THEN '追進度' WHEN 'send' THEN '提案' WHEN 'skip' THEN '略過' WHEN 'lift' THEN '解除' WHEN 'agree' THEN '客戶已確認' WHEN 'stop' THEN '停用網址' WHEN 'renew' THEN '重新產生網址' WHEN 'back' THEN '退回上一階段' WHEN 'cancel' THEN '取消這張單' WHEN 'ready' THEN '辦好' WHEN 'join' THEN '發設定連結' WHEN 'password' THEN '更換密碼' WHEN 'mailbox_back' THEN '按「不是我」換回' ELSE (SELECT k.name FROM principal.vw_principal AS k WHERE (k.type)::text = 'stop' AND (k.code)::text = c.message ->> 'action') END)::character varying(20) AS action_name,
    (CASE WHEN c.message IS NOT NULL THEN COALESCE(c.message -> 'changes', '[]'::jsonb) END)::text AS changes,
    (CASE WHEN c.message IS NOT NULL THEN ARRAY(SELECT (n.item ->> 'name') || '：' || COALESCE(NULLIF(n.item ->> 'from', ''), '—') || ' → ' || COALESCE(NULLIF(n.item ->> 'to', ''), '—')
                                                  FROM jsonb_array_elements(COALESCE(c.message -> 'changes', '[]'::jsonb)) WITH ORDINALITY AS n(item, seat) ORDER BY n.seat) END)::text[] AS notes,
    (CASE WHEN c.message IS NOT NULL THEN -e.id END)::bigint AS "position",
    (CASE WHEN c.message IS NOT NULL THEN to_char(e.created_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI') END)::text AS created_text
   FROM event_log.event_log AS e
  CROSS JOIN LATERAL (SELECT CASE WHEN (e.type)::text = 'change' THEN (e.message)::jsonb END AS message) AS c
  CROSS JOIN LATERAL (SELECT CASE WHEN c.message IS NOT NULL THEN (SELECT jsonb_object_agg(p.employee_no, p.name) FROM principal.vw_principal AS p WHERE (p.type)::text = 'user') ->> (e.employee_no)::text END AS name) AS w;

COMMENT ON VIEW event_log.vw_event_log IS '發生過的事，一件一列，type 同 event_log.type。change 的列是站台畫面上的紀錄：誰在什麼時候對哪一頁的哪一筆做了什麼。';

COMMENT ON COLUMN event_log.vw_event_log.kind IS '這件事的種類（event_log.weigh）：請求分成 request.page＝開頁、request.part＝頁面上的程式另外抓的、request.action＝動作、request.miss＝不存在的網址、request.lack＝從站台自己的頁面連過去卻不存在的網址、asset＝靜態檔；其他照 type。';
COMMENT ON COLUMN event_log.vw_event_log.page IS '[change] 哪一頁的紀錄：user＝人員；role＝角色；organization＝部門；mailbox＝註冊用信箱；service＝監控台的設定；mail＝信件；customer＝客戶；pm＝案件；block＝黑名單；catalog＝目錄管理。';
COMMENT ON COLUMN event_log.vw_event_log.target_no IS '[change] 改的是哪一筆：那一筆在那一頁的編號。';
COMMENT ON COLUMN event_log.vw_event_log.target_name IS '[change] 改的是哪一筆：那一筆當時的名稱。';
COMMENT ON COLUMN event_log.vw_event_log.actor_no IS '[change] 誰做的：人員的 AD。';
COMMENT ON COLUMN event_log.vw_event_log.actor_name IS '[change] 誰做的：他現在的姓名。';
COMMENT ON COLUMN event_log.vw_event_log.actor_text IS '[change] 誰做的，畫面上顯示的字：他現在的姓名；人員不在了是 AD，不是人做的是「—」。';
COMMENT ON COLUMN event_log.vw_event_log.device_text IS '[change] 用哪一台裝置做的，畫面上顯示的字：那一台的裝置名稱和什麼時候加入；不是人做的是「—」。';
COMMENT ON COLUMN event_log.vw_event_log.action IS '[change] create＝新增；update＝修改；delete＝刪除；restore＝復原；retry＝重寄；open＝開新案件；sample＝給客戶；quote＝報價已給客戶；quote_insert＝開報價單；quote_update＝改報價單；quote_delete＝刪報價單；chase＝追進度；send＝提案；skip＝略過；lift＝解除；agree＝客戶已確認；stop＝停用網址；renew＝重新產生網址；mailbox_back＝本人按「不是我」換回本人信箱。';
COMMENT ON COLUMN event_log.vw_event_log.action_name IS '[change] 做了什麼，畫面上顯示的字：新增、修改、刪除、復原、重寄、開新案件、給客戶、報價已給客戶、追進度、提案、略過、解除、客戶已確認、停用網址、重新產生網址、退回上一階段、取消這張單、按「不是我」換回。';
COMMENT ON COLUMN event_log.vw_event_log.changes IS '[change] 改了哪些欄位，JSON 陣列的文字，一個欄位一項：name 是欄位名稱，from 是舊值，to 是新值；密碼、金鑰、權杖不寫值，to 寫「已更換」。';

COMMENT ON COLUMN event_log.vw_event_log.notes IS '[change] 改了哪些欄位寫成的字，一個欄位一項：「名稱：舊值 → 新值」，空的值寫「—」。';

COMMENT ON COLUMN event_log.vw_event_log."position" IS '[change] 在畫面上的先後，新的在前。';
COMMENT ON COLUMN event_log.vw_event_log.created_text IS '[change] 什麼時候做的，公司設定的時區，2026-12-14 14:30 的格式。';

GRANT SELECT ON TABLE event_log.vw_event_log TO kunigo;
