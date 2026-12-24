-- 授權換代碼：目錄管理換了權限 ID 或移除時，組織、角色、人員拿到的功能代碼跟著換或拿掉
CREATE OR REPLACE FUNCTION principal.replace_asset_codes(old_codes text[], new_codes text[]) RETURNS void
    LANGUAGE sql
    AS $$
    UPDATE principal.principal AS p
       SET asset_codes = ARRAY(SELECT CASE WHEN m.old_code IS NULL THEN c.code WHEN c.code LIKE '-%' THEN '-' || m.new_code || substr(c.code, length(m.old_code) + 2) ELSE m.new_code END
                                 FROM unnest(p.asset_codes) WITH ORDINALITY AS c(code, seat)
                                 LEFT JOIN unnest(old_codes, new_codes) AS m(old_code, new_code) ON m.old_code = c.code OR '-' || m.old_code = split_part(c.code, '.', 1)
                                WHERE m.old_code IS NULL OR m.new_code IS NOT NULL
                                ORDER BY c.seat)
     WHERE (p.type)::text IN ('organization', 'role', 'user') AND EXISTS (SELECT 1 FROM unnest(p.asset_codes) AS c(code), unnest(old_codes) AS o(code) WHERE c.code = o.code OR split_part(c.code, '.', 1) = '-' || o.code);
$$;

COMMENT ON FUNCTION principal.replace_asset_codes(text[], text[]) IS '組織、角色、人員拿到的功能代碼，old_codes 的每一個換成 new_codes 同一個位置的代碼，空的是拿掉；功能目錄換代碼、移除一項時呼叫。';
