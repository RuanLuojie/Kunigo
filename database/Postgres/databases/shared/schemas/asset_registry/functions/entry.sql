-- 目錄的每一項：功能目錄登記的模組、目錄、畫面、按鈕，按鈕的代碼跟著它的畫面
CREATE OR REPLACE FUNCTION asset_registry.entry() RETURNS TABLE(id integer, type character varying, code text, title character varying, url character varying, parent_code text, icon character varying, sort_order integer, short_title character varying, is_pinned boolean, is_active boolean, is_public boolean, page_id integer)
    LANGUAGE sql STABLE
    AS $$
    SELECT e.id, e.type, (e.code)::text, e.title, e.url, (e.parent_code)::text, (COALESCE(e.icon, CASE WHEN (e.type)::text = 'page' THEN 'file-text' ELSE 'folder' END))::character varying, e.sort_order, e.short_title, e.is_pinned, e.is_active, e.is_public, NULL::integer
      FROM asset_registry.asset_registry AS e
     WHERE (e.type)::text <> 'component'
    UNION ALL
    SELECT e.id, e.type, (g.code)::text || '.' || lower(split_part((e.url)::text, '.', 2)), e.title, e.url, (g.code)::text, e.icon, e.sort_order, e.short_title, e.is_pinned, e.is_active, e.is_public, g.id
      FROM asset_registry.asset_registry AS e
      JOIN asset_registry.asset_registry AS g ON (g.type)::text = 'page' AND (g.url)::text = split_part((e.url)::text, '.', 1)
     WHERE (e.type)::text = 'component';
$$;

COMMENT ON FUNCTION asset_registry.entry() IS '功能目錄的每一項；按鈕（component）一個用到它的畫面一列，代碼是畫面的代碼加「.」加按鈕的代號，page_id 是那個畫面。';
