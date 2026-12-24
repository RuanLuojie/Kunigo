-- 保險箱的資料：只把登入那一位的加密內容交給他的瀏覽器解開
CREATE VIEW vault_entry.vw_vault_entry WITH (security_invoker = true) AS
 WITH person AS (
         SELECT u.id AS account_id,
            u.employee_no
           FROM principal.vw_principal u
          WHERE (u.type)::text = 'user'::text AND u.id = NULLIF(current_setting('app.account_id'::text, true), ''::text)::integer AND (u.state)::text <> ALL (ARRAY['suspended'::text, 'deleted'::text])
        ), content AS (
         SELECT DISTINCT ON (COALESCE(e.item_id, e.id)) COALESCE(e.item_id, e.id) AS root_id,
            e.iv,
            e.cipher
           FROM vault_entry.vault_entry e
          WHERE ((e.type)::text = ANY (ARRAY['item'::text, 'change'::text]))
          ORDER BY COALESCE(e.item_id, e.id), e.created_at DESC, e.id DESC
        ), live AS (
         SELECT p.account_id,
            v.id,
            v.type,
            v.owner_no,
            v.salt,
            v.iterations,
            COALESCE(c.iv, v.iv) AS iv,
            COALESCE(c.cipher, v.cipher) AS cipher
           FROM vault_entry.vault_entry v
             JOIN person p ON ((p.employee_no)::text = (v.owner_no)::text)
             LEFT JOIN content c ON (c.root_id = v.id)
          WHERE (((v.type)::text = ANY (ARRAY['key'::text, 'item'::text])) AND (NOT (EXISTS ( SELECT 1
                   FROM vault_entry.vault_entry r
                  WHERE (((r.type)::text = 'remove'::text) AND (r.item_id = v.id))))))
        )
 SELECT 'account'::character varying(20) AS type,
    p.account_id,
    p.employee_no AS owner_no,
    NULL::integer AS id,
    NULL::bytea AS salt,
    600000 AS iterations,
    NULL::bytea AS iv,
    NULL::bytea AS cipher,
    NULL::integer AS "position"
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
    (row_number() OVER (PARTITION BY l.account_id, l.type ORDER BY l.id))::integer AS "position"
   FROM live l;

COMMENT ON VIEW vault_entry.vw_vault_entry IS '登入的那一位的保險箱：account 保險箱的主人；key 鑰匙的鹽、回合數與驗證字；item 每一組帳密現在的內容（加密過的）。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.type IS 'account＝保險箱的主人和建保險箱時要用的回合數；key＝鑰匙那一列；item＝一組帳密。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.account_id IS '保險箱主人的帳號編號。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.owner_no IS '保險箱主人的 AD。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.id IS '[key]、[item] 那一列的編號。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.salt IS '[key] 從鑰匙推出金鑰用的鹽。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.iterations IS '[key] 推金鑰的回合數；[account] 建保險箱時要用的回合數（PBKDF2-SHA256，照 OWASP 的建議）。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.iv IS '[key]、[item] 加密用的初始向量。';

COMMENT ON COLUMN vault_entry.vw_vault_entry.cipher IS '[key]、[item] 加密後的內容。';

COMMENT ON COLUMN vault_entry.vw_vault_entry."position" IS '[item] 清單的順序：先加的在前。';

GRANT SELECT ON vault_entry.vw_vault_entry TO kunigo;
