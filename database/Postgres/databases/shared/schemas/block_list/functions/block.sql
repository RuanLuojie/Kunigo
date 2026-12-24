-- 照規則擋一個對象：讓中了規則的對象從這一刻起進不來
CREATE OR REPLACE FUNCTION block_list.block(kind text, target text, why text, rule integer, until timestamp with time zone, only_new boolean) RETURNS void
    LANGUAGE sql
    AS $$
    INSERT INTO block_list.block_list (block_id, type, value, reason, rule_id, expires_at, new_device_only)
    SELECT CASE WHEN b.new_device_only = only_new THEN b.last_id END, kind, target, why, rule, until, only_new
      FROM (SELECT 1) AS one
      LEFT JOIN block_list.vw_block_list AS b ON (b.state)::text = 'blocked' AND (b.type)::text = kind AND b.value = target
     WHERE b.type IS NULL OR (b.new_device_only AND NOT only_new) OR (b.new_device_only = only_new AND b.expires_at IS NOT NULL AND (until IS NULL OR until > b.expires_at));
$$;

COMMENT ON FUNCTION block_list.block(text, text, text, integer, timestamp with time zone, boolean) IS '照規則擋一個對象（kind 種類、target 值、why 規則名稱、rule 規則編號、until 擋到什麼時候，空的是永久、only_new 只擋沒登入過的裝置）：還沒擋著的寫一列；擋著、只在 until 比較晚時寫一列延長，理由、規則、誰擋的照原本的；原本只擋沒登入過的裝置、現在每一台都擋的，換成新的這一筆。';
