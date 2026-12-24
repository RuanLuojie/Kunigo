-- 黑名單的紀錄：管理員新增、改到期時間、解除、復原一筆，各記一筆
CREATE OR REPLACE FUNCTION block_list.log_block() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    shown record;
    held record;
BEGIN
    SELECT v.id, v.value_text, v.expires_text INTO shown FROM block_list.vw_block_list AS v WHERE v.last_id = NEW.id;
    SELECT (o.expires_at IS NOT NULL AND o.expires_at <= o.created_at) AS lift,
           COALESCE(to_char(o.expires_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), '永久') AS expires_text
      INTO held
      FROM block_list.block_list AS o
     WHERE o.type = NEW.type AND o.value = NEW.value AND o.id < NEW.id
     ORDER BY o.id DESC
     LIMIT 1;

    PERFORM event_log.log_change('block', (shown.id)::text, shown.value_text,
        CASE WHEN NEW.block_id IS NULL THEN 'create' WHEN NEW.reason = '解除' THEN 'lift' WHEN held.lift THEN 'restore' ELSE 'update' END,
        CASE WHEN NEW.block_id IS NOT NULL AND (NEW.reason = '解除' OR held.lift) THEN '[]'::jsonb
             ELSE jsonb_build_array(jsonb_build_object('name', '到期時間', 'from', CASE WHEN NEW.block_id IS NULL THEN '' ELSE held.expires_text END, 'to', shown.expires_text)) END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION block_list.log_block() IS '登入的人自己寫進一列時記一筆紀錄：沒指到舊列的是新增；解除的是解除；接在解除後面的是復原；其他的是改到期時間，寫從什麼時候改成什麼時候。';
