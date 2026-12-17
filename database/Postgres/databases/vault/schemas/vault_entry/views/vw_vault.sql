-- 每一位人員各自一個密碼庫；內容都是加密過的亂碼，這裡只把登入的那一位的列交出去，解密在主人的瀏覽器做。
-- 每一組現在的內容、外洩次數、指紋由只新增的事件列算出：最新的 item／change 是內容，最新帶次數的是外洩，最新帶指紋的是指紋；有 remove 就不算。
CREATE VIEW vault_entry.vw_vault WITH (security_invoker = true) AS
 WITH today AS (
         SELECT ((now() AT TIME ZONE 'Asia/Taipei'::text))::date AS d
        ), person AS (
         SELECT u.id AS account_id,
            u.employee_no
           FROM principal.principal u
          WHERE (((u.type)::text = 'user'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(u.employee_no)::text]))))
        ), event AS (
         SELECT COALESCE(e.item_id, e.id) AS root_id,
            e.type,
            e.iv,
            e.cipher,
            e.breach_count,
            e.breach_sealed,
            e.breach_key_version,
            e.created_at,
            e.id
           FROM vault_entry.vault_entry e
          WHERE ((e.type)::text = ANY ((ARRAY['item'::character varying, 'change'::character varying, 'breach'::character varying, 'seal'::character varying])::text[]))
        ), content AS (
         SELECT DISTINCT ON (event.root_id) event.root_id,
            event.iv,
            event.cipher,
            event.created_at AS changed_at
           FROM event
          WHERE ((event.type)::text = ANY ((ARRAY['item'::character varying, 'change'::character varying])::text[]))
          ORDER BY event.root_id, event.created_at DESC, event.id DESC
        ), checked AS (
         SELECT DISTINCT ON (event.root_id) event.root_id,
            event.breach_count,
            event.created_at AS breach_checked_at
           FROM event
          WHERE (event.breach_count IS NOT NULL)
          ORDER BY event.root_id, event.created_at DESC, event.id DESC
        ), sealed AS (
         SELECT DISTINCT ON (event.root_id) event.root_id,
            event.breach_sealed,
            event.breach_key_version
           FROM event
          WHERE (event.breach_sealed IS NOT NULL)
          ORDER BY event.root_id, event.created_at DESC, event.id DESC
        ), entry AS (
         SELECT v.id,
            v.type,
            v.owner_no,
            v.salt,
            v.iterations,
            COALESCE(c.iv, v.iv) AS iv,
            COALESCE(c.cipher, v.cipher) AS cipher,
            v.public_key,
            COALESCE(c.changed_at, v.created_at) AS changed_at,
            b.breach_count,
            b.breach_checked_at,
            s.breach_sealed,
            s.breach_key_version
           FROM (((vault_entry.vault_entry v
             LEFT JOIN content c ON ((c.root_id = v.id)))
             LEFT JOIN checked b ON ((b.root_id = v.id)))
             LEFT JOIN sealed s ON ((s.root_id = v.id)))
          WHERE (((v.type)::text = ANY ((ARRAY['key'::character varying, 'stamp'::character varying, 'item'::character varying])::text[])) AND (NOT (EXISTS ( SELECT 1
                   FROM vault_entry.vault_entry r
                  WHERE (((r.type)::text = 'remove'::text) AND (r.item_id = v.id))))))
        ), live AS (
         SELECT p.account_id,
            v.id,
            v.type,
            v.owner_no,
            v.salt,
            v.iterations,
            v.iv,
            v.cipher,
            v.public_key,
            v.changed_at,
            v.breach_count,
            v.breach_checked_at,
            v.breach_sealed,
            v.breach_key_version,
            (t.d - ((v.changed_at AT TIME ZONE 'Asia/Taipei'::text))::date) AS age_days,
            (k.rotate_days - (t.d - ((v.changed_at AT TIME ZONE 'Asia/Taipei'::text))::date)) AS due_days
           FROM (((entry v
             JOIN person p ON (((p.employee_no)::text = (v.owner_no)::text)))
             CROSS JOIN today t)
             LEFT JOIN vault_entry.vault_entry k ON ((((k.type)::text = 'key'::text) AND ((k.owner_no)::text = (v.owner_no)::text))))
        )
 SELECT 'account'::character varying(20) AS type,
    p.account_id,
    p.employee_no AS owner_no,
    NULL::integer AS id,
    NULL::bytea AS salt,
    NULL::integer AS iterations,
    NULL::bytea AS iv,
    NULL::bytea AS cipher,
    NULL::bytea AS public_key,
    NULL::timestamp with time zone AS changed_at,
    NULL::integer AS seat,
    ( SELECT max(i.age_days) AS max
           FROM live i
          WHERE ((i.account_id = p.account_id) AND ((i.type)::text = 'item'::text))) AS age_days,
    ( SELECT min(i.due_days) AS min
           FROM live i
          WHERE ((i.account_id = p.account_id) AND ((i.type)::text = 'item'::text))) AS due_days,
    ( SELECT max(i.breach_count) AS max
           FROM live i
          WHERE ((i.account_id = p.account_id) AND ((i.type)::text = 'item'::text))) AS breach_count,
    NULL::timestamp with time zone AS breach_checked_at,
    (( SELECT count(*) AS count
           FROM live i
          WHERE ((i.account_id = p.account_id) AND ((i.type)::text = 'item'::text))))::integer AS item_count,
    ( SELECT to_char(max((i.changed_at AT TIME ZONE 'Asia/Taipei'::text)), 'YYYY-MM-DD'::text) AS to_char
           FROM live i
          WHERE ((i.account_id = p.account_id) AND ((i.type)::text = 'item'::text))) AS last_changed,
    NULL::bytea AS breach_sealed,
    NULL::integer AS breach_key_version
   FROM person p
UNION ALL
 SELECT l.type,
    l.account_id,
    l.owner_no,
    l.id,
    l.salt,
    l.iterations,
    l.iv,
    l.cipher,
    l.public_key,
    l.changed_at,
    (row_number() OVER (PARTITION BY l.account_id, l.type ORDER BY l.breach_count DESC NULLS LAST, l.due_days, l.id))::integer AS seat,
    l.age_days,
    l.due_days,
    l.breach_count,
    l.breach_checked_at,
    NULL::integer AS item_count,
    NULL::text AS last_changed,
    l.breach_sealed,
    l.breach_key_version
   FROM live l;

COMMENT ON VIEW vault_entry.vw_vault IS 'One Password：account 密碼庫主人（有幾組、最久幾天沒換、最少還剩幾天該換、最多外洩幾次、最近一次修改）；key 主密碼的鹽、回合數與驗證字；stamp 保險箱的印章（鎖住的私鑰與印鑑樣本）；item 每一組帳密的亂碼，連同幾天沒換、還剩幾天該換、外洩幾次，seat 是外洩多的在前、再來該換的在前。';

COMMENT ON COLUMN vault_entry.vw_vault.type IS 'account＝密碼庫主人；key＝主密碼那一列；stamp＝保險箱的印章；item＝一組帳密。';

COMMENT ON COLUMN vault_entry.vw_vault.account_id IS '密碼庫主人的帳號編號，查詢照登入的那一位比對。';

COMMENT ON COLUMN vault_entry.vw_vault.owner_no IS '密碼庫主人的 AD。';

COMMENT ON COLUMN vault_entry.vw_vault.id IS '[key]、[stamp]、[item] 那一列的編號。';

COMMENT ON COLUMN vault_entry.vw_vault.salt IS '[key] 推金鑰用的鹽。';

COMMENT ON COLUMN vault_entry.vw_vault.iterations IS '[key] 推金鑰的回合數。';

COMMENT ON COLUMN vault_entry.vw_vault.iv IS '[key]、[stamp]、[item] 加密用的初始向量。';

COMMENT ON COLUMN vault_entry.vw_vault.cipher IS '[key]、[stamp]、[item] 加密後的內容。';

COMMENT ON COLUMN vault_entry.vw_vault.public_key IS '[stamp] 保險箱印章的印鑑樣本（公鑰，SPKI）；n8n 用它驗每一步的章。';

COMMENT ON COLUMN vault_entry.vw_vault.changed_at IS '[item] 內容最後一次換掉的時刻。';

COMMENT ON COLUMN vault_entry.vw_vault.seat IS '[item] 清單的順序：外洩次數多的在前，再來是還剩幾天該換少的在前。';

COMMENT ON COLUMN vault_entry.vw_vault.age_days IS '[item] 距離上次換掉幾天（台北時間）；[account] 所有組裡最久的那一組幾天。';

COMMENT ON COLUMN vault_entry.vw_vault.due_days IS '[item] 還剩幾天該換，負數是已經過了幾天；[account] 所有組裡最少的那一組。';

COMMENT ON COLUMN vault_entry.vw_vault.breach_count IS '[item] 外洩過幾次，還沒查過是空的；[account] 所有組裡最多的那一組。';

COMMENT ON COLUMN vault_entry.vw_vault.breach_checked_at IS '[item] 最後一次查外洩的時刻。';

COMMENT ON COLUMN vault_entry.vw_vault.item_count IS '[account] 保險箱裡有幾組。';

COMMENT ON COLUMN vault_entry.vw_vault.last_changed IS '[account] 最近一次換掉任何一組的日期（台北時間，YYYY-MM-DD）；一組都沒有是空的。';

COMMENT ON COLUMN vault_entry.vw_vault.breach_sealed IS '[item] 用 n8n 那對鑰匙的公鑰鎖住的密碼 SHA-1；n8n 用私鑰解開查外洩。';

COMMENT ON COLUMN vault_entry.vw_vault.breach_key_version IS '[item] breach_sealed 用第幾版的鑰匙鎖的；空的是還沒鎖過。';

GRANT SELECT ON vault_entry.vw_vault TO kunigo;
