-- 規則能選的：資料欄位、站台功能、封鎖對象、通知信範本
CREATE OR REPLACE FUNCTION detection_rule.choices() RETURNS TABLE(kind text, code text, name text)
    LANGUAGE sql STABLE
    AS $$
    SELECT 'field', f.field, f.note FROM detection_rule.fields() AS f
    UNION ALL
    SELECT 'group', k.code, k.name FROM block_list.kind(NULL) AS k
    UNION ALL
    SELECT 'group', 'asn', '同網路的 IP'
    UNION ALL
    (SELECT 'letter', t.code, t.name FROM message_template.vw_message_template AS t WHERE t.type = 'letter' AND t.pickable ORDER BY t."position")
    UNION ALL
    (SELECT 'api', '.' || replace((a.url)::text, '/', 'Controller.') || ' ', a.title || CASE WHEN (a.type)::text = 'page' THEN '：開啟頁面' ELSE '' END
      FROM asset_registry.entry() AS a
     WHERE (a.type)::text IN ('endpoint', 'page') AND a.is_active AND (a.url)::text ~ '^[A-Za-z]+/[A-Za-z]+$'
     ORDER BY (a.type)::text, a.id);
$$;

COMMENT ON FUNCTION detection_rule.choices() IS '寫規則時能選的每一項：kind 是 field（資料欄位）、api（一個站台功能，code 是條件 endpoint contains 後面的字，name 寫成「頁面：功能」）、group（封鎖對象，也照它分開數；asn 只有合起來數、擋其中的 IP 的規則能用）、letter（通知信範本：安全信和自己新增的）。';

GRANT EXECUTE ON FUNCTION detection_rule.choices() TO kunigo;
