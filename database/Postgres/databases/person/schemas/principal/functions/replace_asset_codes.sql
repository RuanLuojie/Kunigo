-- 開給目錄管理叫的：畫面換了權限 ID，原本拿到它的組織、角色、人員改拿新的；移除的畫面、目錄、元件，從每一個組織、角色、人員拿掉
-- p_old 是原本的代碼，p_new 是同一個位置換成的代碼，空的是拿掉；那個畫面不能按的按鈕（「-」加代碼加「.」加代號）跟著換、跟著拿掉；其他代碼和順序不動；改到的每一列照樣記一筆 change
CREATE FUNCTION principal.replace_asset_codes(p_old text[], p_new text[]) RETURNS integer
    LANGUAGE sql
    AS $$
    WITH done AS (
        UPDATE principal.principal AS p
           SET asset_codes = ARRAY(SELECT CASE WHEN m.old_code IS NULL THEN c.code WHEN c.code LIKE '-%' THEN '-' || m.new_code || substr(c.code, length(m.old_code) + 2) ELSE m.new_code END
                                     FROM unnest(p.asset_codes) WITH ORDINALITY AS c(code, seat)
                                     LEFT JOIN unnest(p_old, p_new) AS m(old_code, new_code) ON m.old_code = c.code OR '-' || m.old_code = split_part(c.code, '.', 1)
                                    WHERE m.old_code IS NULL OR m.new_code IS NOT NULL
                                    ORDER BY c.seat)
         WHERE (p.type)::text IN ('organization', 'role', 'user') AND EXISTS (SELECT 1 FROM unnest(p.asset_codes) AS c(code), unnest(p_old) AS o(code) WHERE c.code = o.code OR split_part(c.code, '.', 1) = '-' || o.code)
        RETURNING 1
    )
    SELECT count(*)::integer FROM done;
$$;
COMMENT ON FUNCTION principal.replace_asset_codes(text[], text[]) IS '組織、角色、人員拿到的功能代碼換成新的或拿掉：p_old 的每一個換成 p_new 同一個位置的代碼，空的是拿掉；回改了幾列。';
GRANT EXECUTE ON FUNCTION principal.replace_asset_codes(text[], text[]) TO kunigo;
