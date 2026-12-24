-- 登入主題的規則：這次登入過不過、一台裝置能不能核准或撤銷、通知信的連結能不能用
CREATE OR REPLACE FUNCTION access_key.check_access() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    held text;
    known boolean;
BEGIN
    IF (NEW.type)::text = 'login' THEN
        NEW.email := lower(btrim(NEW.email));
        NEW.used_at := now();
        NEW.owner_no := COALESCE(NEW.owner_no, (SELECT v.employee_no FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'account' AND (v.email)::text = (NEW.email)::text));
        known := access_key.is_known((NEW.owner_no)::text, NEW.ip_address, NEW.device_hash);
        held := (SELECT h.step FROM access_key.held_now((NEW.owner_no)::text, (NEW.email)::text, known) AS h);
        NEW.revoked_by := CASE
            WHEN held IS NOT NULL THEN held
            WHEN NEW.owner_no IS NULL THEN 'wrong'
            WHEN (NEW.revoked_by)::text = 'wrong' AND known THEN 'wrong_known'
            ELSE NEW.revoked_by END;
    ELSIF (NEW.type)::text IN ('approve', 'revoke') THEN
        SELECT v.step INTO held FROM access_key.vw_access_key AS v
         WHERE (v.type)::text = 'ticket' AND (v.code)::text = (NEW.target_code)::text AND v.employee_no IS NOT DISTINCT FROM NEW.owner_no;
        PERFORM public.refuse(
            CASE WHEN held IS NULL THEN '找不到這台裝置' END,
            CASE WHEN (NEW.type)::text = 'approve' AND held <> 'pending'
                  AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS k WHERE (k.type)::text IN ('join_code', 'setup') AND (k.code)::text = (NEW.approved_by)::text) THEN '這台裝置不是在等核准' END);
        NEW.revoked_by := CASE WHEN (NEW.type)::text = 'revoke' AND (NEW.revoked_by)::text = 'revoke' AND held = 'pending' THEN 'refuse' ELSE NEW.revoked_by END;
    ELSIF (NEW.type)::text = 'logout_all' THEN
        NEW.owner_no := COALESCE(NEW.owner_no, (SELECT v.employee_no FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'notice' AND (v.code)::text = (NEW.code)::text));
        PERFORM public.refuse(CASE WHEN NEW.owner_no IS NULL THEN '這個連結無法使用，可能已經用過或過期了' END);
    ELSIF (NEW.type)::text = 'mailbox_back' THEN
        NEW.owner_no := (SELECT v.employee_no FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'notice' AND (v.step)::text = 'mailbox_back' AND (v.code)::text = (NEW.code)::text AND v.active);
        PERFORM public.refuse(CASE WHEN NEW.owner_no IS NULL THEN '這個連結無法使用，可能已經用過或過期了' END);
        SELECT m.code, m.email INTO NEW.target_code, NEW.email FROM access_key.mailbox_first((NEW.owner_no)::text) AS m;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION access_key.check_access() IS '寫進 access_key 之前（觸發器 access_key_check）：登入照信箱找到人員，帳號、信箱或信箱的網域在黑名單上、黑名單只擋沒登入過的裝置而這台沒登入過、對不到人員、登入過的裝置打錯密碼的寫明沒過的原因；核准、撤銷的裝置要是那個人的，用另一台裝置核准的還要正在等核准；撤銷的那台正在等核准就記成拒絕（refuse）；登出所有裝置照信上的權杖找到人員，找不到就擋下；換回本人信箱照信上的權杖找到人員，補上要換回哪一個。擋下的訊息是給使用者看的字。';
