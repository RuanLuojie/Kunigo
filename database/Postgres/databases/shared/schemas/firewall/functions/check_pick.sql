-- 選 IP 清單的檢查：只能選畫面上列著的那幾份，記下是哪一個帳號的
CREATE OR REPLACE FUNCTION firewall.check_pick() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    SELECT f.cf_account_id INTO NEW.cf_account_id FROM firewall.vw_firewall AS f WHERE f.kind = 'choice' AND f.name = NEW.list_name;
    PERFORM public.refuse(CASE WHEN NOT FOUND THEN '這份清單已經不能選了，重新整理後再看一次' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION firewall.check_pick() IS '管理員選一份現有的 IP 清單給 Kunigo 用：只能選 vw_firewall 列出來的（kind 是 choice），別的不收；帳號照列出來的那一份填。';
