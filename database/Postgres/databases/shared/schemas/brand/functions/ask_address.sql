-- 開始檢查網域：改站台網址的人、剛登入的管理員，從他的瀏覽器走一遍那個網址之前先拿一組代碼
CREATE OR REPLACE FUNCTION brand.ask_address(address text) RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    code text := encode(public.gen_random_bytes(16), 'hex');
BEGIN
    PERFORM public.refuse(CASE WHEN NULLIF(current_setting('app.account_id', true), '') IS NULL THEN '要先登入' END);

    PERFORM event_log.record(jsonb_build_object('type', 'address_ask', 'target', left(rtrim(btrim(address), '/'), 255), 'notice_token', code, 'device', NULLIF(current_setting('app.login', true), '')));

    RETURN code;
END;
$$;

COMMENT ON FUNCTION brand.ask_address(text) IS '開始檢查一個網址（address）有沒有接到這個站台：記一件 address_ask，回傳這一次檢查的代碼，10 分鐘內用一次；要登入才能檢查。';

GRANT EXECUTE ON FUNCTION brand.ask_address(text) TO kunigo;
