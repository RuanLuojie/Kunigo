-- 登入事件紀錄：登入、核准、拒絕新裝置、登出所有裝置寫進來時，在事件紀錄記一件事，讓偵測規則判斷要不要寄安全信
CREATE OR REPLACE FUNCTION access_key.log_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF (NEW.type)::text = 'logout_all' THEN
        PERFORM event_log.record(jsonb_build_object('type', 'logout_all', 'employee_no', NEW.owner_no, 'device', NEW.code));
        RETURN NULL;
    END IF;
    PERFORM event_log.record((to_jsonb(l) - ARRAY['id', 'account_id', 'created_at', 'updated_at']) || jsonb_build_object(
                'type', CASE (NEW.type)::text
                             WHEN 'login' THEN v.audit_type
                             WHEN 'revoke' THEN 'device_refused'
                             ELSE CASE WHEN EXISTS (SELECT 1 FROM access_key.access_key AS j WHERE (j.type)::text IN ('join_code', 'setup') AND (j.code)::text = (NEW.approved_by)::text) THEN 'device_join' ELSE 'device_add' END END,
                'employee_no', v.employee_no,
                'target', l.email,
                'reason', l.revoked_by,
                'device', v.code,
                'device_name', v.title,
                'notice_token', v.notice_token))
       FROM access_key.vw_access_key AS v
       JOIN access_key.access_key AS l ON (l.type)::text = 'login' AND (l.code)::text = (v.code)::text
      WHERE (v.type)::text = 'ticket' AND (v.code)::text = CASE WHEN (NEW.type)::text = 'login' THEN (NEW.code)::text ELSE (NEW.target_code)::text END
        AND CASE (NEW.type)::text
                 WHEN 'login' THEN v.audit_type IS NOT NULL
                 WHEN 'approve' THEN (v.step)::text = 'done'
                 WHEN 'revoke' THEN v.network IS DISTINCT FROM ip_range.network_of(NULLIF(current_setting('app.ip', true), '')::inet)
                      AND NOT EXISTS (SELECT 1 FROM access_key.vw_access_key AS m WHERE (m.type)::text = 'ticket' AND (m.employee_no)::text = (v.employee_no)::text AND m.active AND m.network = v.network)
                 ELSE true END
      LIMIT 1;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION access_key.log_event() IS '寫進登入、核准、拒絕等核准的裝置、登出所有裝置時，在事件紀錄記一件事（登入的各種結果、device_join、device_add、device_refused、logout_all）；拒絕的那台跟本人登入著的裝置、按的人（連線設定 app.ip）同一個網段就不記，帶上裝置名稱和「不是我」連結的權杖；安全信由 event 庫照偵測規則排。';
