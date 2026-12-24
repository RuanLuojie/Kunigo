-- 什麼時候解除的：解除之後次數從 0 重新數
CREATE OR REPLACE FUNCTION block_list.lifted_at(kind text, target text) RETURNS timestamp with time zone
    LANGUAGE sql STABLE
    AS $$
    SELECT max(b.created_at) FROM block_list.block_list AS b WHERE (b.type)::text = lifted_at.kind AND b.value = lifted_at.target AND b.expires_at <= b.created_at;
$$;

COMMENT ON FUNCTION block_list.lifted_at(text, text) IS '一個對象（kind 種類、target 值）最近一次在黑名單解除的時刻；沒解除過是空的。';
