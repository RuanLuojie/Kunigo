-- 版面：使用者選單（account、role）。
CREATE VIEW principal.vw_layout WITH (security_invoker = true) AS
 WITH person AS (
         SELECT u.id AS account_id,
            u.employee_no,
            u.name,
            u.parent_nos
           FROM principal.principal u
          WHERE (((u.type)::text = 'user'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(u.employee_no)::text]))))
        ), held AS (
         SELECT p.account_id,
            r.employee_no,
            r.name,
            r.description,
            r.parent_nos,
            (h.n)::integer AS sort_order
           FROM ((person p
             CROSS JOIN LATERAL unnest(p.parent_nos) WITH ORDINALITY h(no, n))
             JOIN principal.principal r ON ((((r.employee_no)::text = h.no) AND ((r.type)::text = 'role'::text) AND NOT (EXISTS ( SELECT 1 FROM principal.principal e WHERE ((e.type)::text = ANY (ARRAY['suspend'::text, 'delete'::text])) AND (e.parent_nos @> ARRAY[(r.employee_no)::text]))))))
        )
 SELECT 'account'::character varying AS type,
    p.account_id,
    (p.name)::character varying AS name,
    (p.employee_no)::character varying AS code,
    NULL::character varying AS description,
    ( SELECT ((((o.name)::text || ' · '::text) || (h.name)::text))::character varying AS "varchar"
           FROM (held h
             JOIN principal.principal o ON (((o.employee_no)::text = h.parent_nos[1])))
          WHERE (h.account_id = p.account_id)
          ORDER BY h.sort_order
         LIMIT 1) AS title,
    NULL::integer AS sort_order,
    (( SELECT count(*) AS count
           FROM held h
          WHERE (h.account_id = p.account_id)))::integer AS role_count
   FROM person p
UNION ALL
 SELECT 'role'::character varying AS type,
    h.account_id,
    h.name,
    h.employee_no AS code,
    h.description,
    NULL::character varying AS title,
    h.sort_order,
    NULL::integer AS role_count
   FROM held h
  ORDER BY 2, 1, 7;

COMMENT ON VIEW principal.vw_layout IS '版面：account＝登入者，role＝持有的角色。';

COMMENT ON COLUMN principal.vw_layout.type IS 'account＝登入者；role＝持有的角色。';

COMMENT ON COLUMN principal.vw_layout.account_id IS '帳號編號；role 列為持有者。';

COMMENT ON COLUMN principal.vw_layout.code IS '[account] 登入者 AD；[role] 角色 AD。';

COMMENT ON COLUMN principal.vw_layout.title IS '[account] 組織 · 角色（第一個角色）。';

COMMENT ON COLUMN principal.vw_layout.sort_order IS '[role] parent_nos 中的順位。';

COMMENT ON COLUMN principal.vw_layout.role_count IS '[account] 持有的啟用中角色數。';

GRANT SELECT ON principal.vw_layout TO kunigo;
