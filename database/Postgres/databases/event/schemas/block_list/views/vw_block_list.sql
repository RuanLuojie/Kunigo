-- 「黑名單」頁列出來的：名單上的每一列，加上畫面上的字和現在擋不擋
CREATE VIEW block_list.vw_block_list WITH (security_invoker = true) AS
SELECT b.id,
       (CASE WHEN b.lifted_at IS NULL AND (b.expires_at IS NULL OR b.expires_at > now()) THEN 'blocked' ELSE 'ended' END)::character varying(10) AS state,
       (b.lifted_at > now() - interval '15 seconds') IS TRUE AS can_restore,
       b.type,
       (CASE b.type WHEN 'ip' THEN 'IP' WHEN 'network' THEN '網段' WHEN 'country' THEN '國家' WHEN 'user_agent' THEN '瀏覽器識別字' WHEN 'path' THEN '路徑' WHEN 'account' THEN '帳號' WHEN 'target' THEN '信箱' WHEN 'email_domain' THEN '信箱網域' ELSE b.type END)::character varying(40) AS type_text,
       b.value,
       concat_ws(' ', b.value, p.name) AS value_text,
       b.reason,
       b.rule_id,
       b.blocked_by,
       b.expires_at,
       COALESCE(to_char(b.expires_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD"T"HH24:MI'), '')::character varying(16) AS expires_wall,
       COALESCE(to_char(b.expires_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'), '一直擋')::character varying(16) AS expires_text,
       b.lifted_at,
       b.blocked_at,
       to_char(b.blocked_at AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI')::character varying(16) AS created_text,
       b.account_id,
       b.updated_at
  FROM block_list.block_list AS b
  LEFT JOIN LATERAL (SELECT u.name FROM principal.vw_principal AS u WHERE (b.type)::text = 'account' AND (u.type)::text = 'user' AND (u.employee_no)::text = b.value LIMIT 1) AS p ON true;

COMMENT ON VIEW block_list.vw_block_list IS '黑名單的每一列，「黑名單」頁讀：擋的是什麼、為什麼、擋到什麼時候、現在擋不擋、還能不能復原。';
COMMENT ON COLUMN block_list.vw_block_list.id IS '編號。';
COMMENT ON COLUMN block_list.vw_block_list.state IS 'blocked＝還擋著；ended＝已經到期或解除。';
COMMENT ON COLUMN block_list.vw_block_list.can_restore IS '剛解除，還能復原：畫面上寫 10 秒，多留 5 秒。';
COMMENT ON COLUMN block_list.vw_block_list.type IS '擋的是哪一種，同 block_list.type。';
COMMENT ON COLUMN block_list.vw_block_list.type_text IS '種類在畫面上的字。';
COMMENT ON COLUMN block_list.vw_block_list.value IS '擋的值。';
COMMENT ON COLUMN block_list.vw_block_list.value_text IS '擋的值在畫面上的字：帳號後面加姓名，其他就是那個值。';
COMMENT ON COLUMN block_list.vw_block_list.reason IS '為什麼擋：偵測規則的名稱；人工新增的是「手動」。';
COMMENT ON COLUMN block_list.vw_block_list.rule_id IS '照哪一條規則寫入的；人工登記的是空的。';
COMMENT ON COLUMN block_list.vw_block_list.blocked_by IS '誰登記的：人員的 AD；照規則寫入的是空的。';
COMMENT ON COLUMN block_list.vw_block_list.expires_at IS '擋到什麼時候；空的是一直擋。';
COMMENT ON COLUMN block_list.vw_block_list.expires_wall IS '擋到什麼時候，台北時間，日期時間欄位要的格式（2026-12-16T14:30）；一直擋是空字串。';
COMMENT ON COLUMN block_list.vw_block_list.expires_text IS '擋到什麼時候，台北時間，畫面上的字（2026-12-16 14:30）；一直擋寫「一直擋」。';
COMMENT ON COLUMN block_list.vw_block_list.lifted_at IS '提早解除的時刻；空的是沒有解除。';
COMMENT ON COLUMN block_list.vw_block_list.blocked_at IS '這一次從什麼時候開始擋。';
COMMENT ON COLUMN block_list.vw_block_list.created_text IS '這一次從什麼時候開始擋，台北時間，畫面上的字。';
COMMENT ON COLUMN block_list.vw_block_list.account_id IS '看得到這一列的帳號編號；空的是每個人都看得到。';
COMMENT ON COLUMN block_list.vw_block_list.updated_at IS '最後一次改動的時刻（例如延長、解除）。';

GRANT SELECT ON block_list.vw_block_list TO kunigo;
