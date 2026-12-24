-- 功能代碼的規則：給組織、角色、人員的功能要是功能目錄裡有的
CREATE OR REPLACE FUNCTION principal.check_asset_codes() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM public.refuse('找不到這個功能：' || asset_registry.missing_codes(NEW.asset_codes));
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.check_asset_codes() IS '新增、修改組織、角色、人員的功能代碼之前（觸發器 principal_check_asset_codes）：每一個代碼要是功能目錄裡有的，沒有的擋下，錯誤訊息是給使用者看的字。';
