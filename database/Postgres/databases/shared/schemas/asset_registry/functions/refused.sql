-- 動作要不要擋：送來的動作裡有一個歸他不能按的按鈕管，就不做
CREATE OR REPLACE FUNCTION asset_registry.refused(controller text, action text, keys text[]) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (
        SELECT 1
          FROM asset_registry.vw_asset_registry AS v
          JOIN asset_registry.asset_registry AS c ON (c.type)::text = 'component' AND (c.url)::text = (v.page_url)::text || '.' || (v.part)::text
         WHERE (v.type)::text = 'asset' AND (v.asset_type)::text = 'component' AND NOT v.granted
           AND (lower((v.page_url)::text) = lower(asset_registry.page_of(refused.controller, refused.action)) AND ((v.part)::text = ANY (refused.keys) OR c.acts && refused.keys)
                OR EXISTS (SELECT 1 FROM unnest(c.acts) AS a(act) CROSS JOIN unnest(refused.keys) AS k(key) WHERE lower(a.act) = lower(refused.controller || '.' || k.key))));
$$;

COMMENT ON FUNCTION asset_registry.refused(text, text, text[]) IS '登入的那一位（連線設定 app.account_id）在控制器這個動作的畫面上，keys 這幾個動作裡有沒有一個不能做：動作的名字就是按鈕的代號，或是寫在按鈕的 acts 裡。';

GRANT EXECUTE ON FUNCTION asset_registry.refused(text, text, text[]) TO kunigo;
