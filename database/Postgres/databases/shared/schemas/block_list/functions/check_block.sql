-- 黑名單的規則：手動新增、改到期時間、解除、復原能不能做，做得成的補齊這一列
CREATE OR REPLACE FUNCTION block_list.check_block() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    held record;
    kind record;
    me record;
    fits boolean;
BEGIN
    IF NEW.block_id IS NOT NULL THEN
        SELECT v.* INTO held FROM block_list.block_list o JOIN block_list.vw_block_list v ON v.type = o.type AND v.value = o.value WHERE o.id = NEW.block_id;
        NEW.expires_at := CASE WHEN NEW.reason = '解除' THEN now()
                               WHEN NEW.reason = '復原' OR date_trunc('minute', held.expires_at) = NEW.expires_at THEN held.expires_at
                               ELSE NEW.expires_at END;
        PERFORM public.refuse(
            CASE WHEN NEW.reason = '復原' AND held.can_restore IS NOT TRUE THEN '超過 ' || public.undo_seconds() || ' 秒，無法復原；要擋就重新新增' END,
            CASE WHEN NEW.reason <> '復原' AND held.state IS DISTINCT FROM 'blocked' THEN '這一筆已經到期或解除，重新整理後再看' END,
            CASE WHEN NEW.reason NOT IN ('解除', '復原') AND held.state = 'blocked' AND NEW.expires_at <= now() THEN '到期時間要比現在晚' END);
        NEW.type := held.type;
        NEW.value := held.value;
        NEW.rule_id := CASE WHEN NEW.reason <> '解除' THEN held.rule_id END;
        NEW.new_device_only := held.new_device_only;
        NEW.blocked_by := CASE WHEN NEW.reason = '解除' THEN NEW.blocked_by ELSE held.blocked_by END;
        NEW.reason := CASE WHEN NEW.reason = '解除' THEN NEW.reason ELSE held.reason END;
        RETURN NEW;
    END IF;

    NEW.value := btrim(NEW.value);
    NEW.value := CASE WHEN NEW.type = 'country' THEN upper(NEW.value)
                      WHEN NEW.type = 'target' THEN lower(NEW.value)
                      WHEN NEW.type = 'email_domain' THEN ltrim(lower(NEW.value), '@')
                      WHEN NEW.type = 'ip' AND NEW.value !~ '/' AND pg_input_is_valid(NEW.value, 'inet') THEN host(NEW.value::inet)
                      WHEN NEW.type = 'network' AND NEW.value ~ '/' AND pg_input_is_valid(NEW.value, 'inet') THEN network(NEW.value::inet)::text
                      ELSE NEW.value END;
    fits := CASE NEW.type
                 WHEN 'ip' THEN NEW.value !~ '/' AND pg_input_is_valid(NEW.value, 'inet')
                 WHEN 'network' THEN NEW.value ~ '/' AND pg_input_is_valid(NEW.value, 'cidr')
                 WHEN 'country' THEN NEW.value = ANY (string_to_array('AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CR CU CV CW CX CY CZ DE DJ DK DM DO DZ EC EE EG EH ER ES ET FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM US UY UZ VA VC VE VG VI VN VU WF WS YE YT ZA ZM ZW', ' '))
                 WHEN 'user_agent' THEN char_length(NEW.value) BETWEEN 1 AND 500
                 WHEN 'path' THEN NEW.value ~ '^/[^\s?#]*$'
                 WHEN 'account' THEN NEW.value ~ '^[0-9]{8,}$'
                 WHEN 'target' THEN NEW.value ~ '^[^\s@]+@([a-z0-9-]+\.)+[a-z]{2,}$'
                 WHEN 'email_domain' THEN NEW.value ~ '^([a-z0-9-]+\.)+[a-z]{2,}$'
            END;
    SELECT k.* INTO kind FROM block_list.kind(NEW.type) k;
    SELECT u.employee_no, lower(u.email) AS email INTO me FROM principal.vw_principal u WHERE u.type = 'user' AND u.id = NULLIF(current_setting('app.account_id', true), '')::integer;

    PERFORM public.refuse(
        CASE WHEN kind.example IS NULL THEN '要選種類' END,
        CASE WHEN fits IS NOT TRUE THEN '「' || kind.name || '」的格式不對，例：' || kind.example END,
        CASE WHEN fits AND NEW.type = 'ip' AND ip_range.is_ours(NEW.value::inet) THEN NEW.value || ' 是這台電腦、容器或 Cloudflare 的位址，不能擋' END,
        CASE WHEN fits AND NEW.type = 'account' AND NOT EXISTS (SELECT 1 FROM principal.vw_principal u WHERE u.type = 'user' AND u.employee_no = NEW.value AND u.state <> 'deleted') THEN '沒有編號是 ' || NEW.value || ' 的人員' END,
        CASE WHEN fits AND EXISTS (SELECT 1 FROM block_list.vw_block_list b WHERE (b.state)::text = 'blocked' AND b.type = NEW.type AND b.value = NEW.value) THEN NEW.value || ' 已經在黑名單上' END,
        CASE WHEN fits AND CASE NEW.type WHEN 'account' THEN NEW.value = me.employee_no WHEN 'target' THEN NEW.value = me.email WHEN 'email_domain' THEN NEW.value = split_part(me.email, '@', 2)
                                ELSE event_log.used_by(me.employee_no, NEW.type, NEW.value) END THEN '這一筆會擋到你自己' END,
        CASE WHEN NEW.expires_at <= now() THEN '到期時間要比現在晚' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION block_list.check_block() IS '黑名單寫進一列之前（觸發器 block_list_check；照規則第一次擋一個對象的不管）：不能做的擋下，錯誤訊息是給使用者看的字；做得成的補齊。帶 block_id 的是改已經擋著的那一個：種類、值、為什麼、誰擋的照原本的，理由寫「解除」的擋到現在，寫「復原」的回到解除前。沒有 block_id 的是手動新增：值整理成同一種寫法；登入的人最近 30 天自己用過的 IP、國家、瀏覽器識別字、路徑，和自己的帳號、信箱不能擋；自己人的位址也不能擋。';
