-- 按「不是我」換回本人信箱：設定連結作廢、換了信箱之後才加入的裝置登出、信箱換回去
CREATE OR REPLACE FUNCTION access_key.undo_mailbox() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    first record;
BEGIN
    SELECT k.id, k.target_code, k.created_at INTO first FROM access_key.access_key AS k WHERE (k.type)::text = 'mailbox' AND (k.code)::text = (NEW.target_code)::text;

    PERFORM access_key.issue_key('setup', (NEW.owner_no)::text, replace(gen_random_uuid()::text, '-', ''), now());

    INSERT INTO access_key.access_key (type, owner_no, target_code, revoked_by)
    SELECT 'revoke', v.employee_no, v.code, 'refuse'
      FROM access_key.vw_access_key AS v
      JOIN access_key.access_key AS l ON (l.type)::text = 'login' AND (l.code)::text = (v.code)::text
     WHERE (v.type)::text = 'ticket' AND (v.employee_no)::text = (NEW.owner_no)::text AND v.id > first.id
       AND (v.step)::text IN ('done', 'pending', 'join')
       AND NOT access_key.is_known((NEW.owner_no)::text, l.ip_address, l.device_hash, first.id);

    PERFORM principal.restore_mailbox((NEW.owner_no)::text, (NEW.email)::text, (first.target_code)::text, first.created_at);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION access_key.undo_mailbox() IS '寫進 mailbox_back 之後（觸發器 access_key_undo_mailbox）：發一條已經過期的設定連結，讓先前發的都不能用；換信箱之前沒加入過的裝置，換了之後登入的都撤銷成拒絕（refuse），它的 IP 照偵測規則擋；再把本人信箱換回去。';
