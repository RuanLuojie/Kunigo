-- 記下保險箱被打開：每一次打開、建立都記一筆，要不要寄信由防火牆的規則決定
CREATE OR REPLACE FUNCTION vault_entry.log_vault(kind text) RETURNS void
    LANGUAGE sql
    AS $$
    SELECT event_log.record(jsonb_build_object('type', log_vault.kind, 'employee_no', v.owner_no))
      FROM vault_entry.vw_vault_entry AS v
     WHERE (v.type)::text = 'key';
$$;

COMMENT ON FUNCTION vault_entry.log_vault(text) IS '登入的人（連線設定 app.account_id）的保險箱被打開（kind 是 vault_open）、建立（vault_new）時記一筆事件紀錄；還沒有保險箱的沒有東西可以打開，不記。';

GRANT EXECUTE ON FUNCTION vault_entry.log_vault(text) TO kunigo;
