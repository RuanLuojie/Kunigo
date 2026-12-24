-- 公司資料的規則：信和畫面上寫的公司名稱、信箱、網址要對
CREATE OR REPLACE FUNCTION brand.check_brand() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.name := btrim(NEW.name);
    NEW.domain := lower(btrim(NEW.domain));
    NEW.support_email := NULLIF(btrim(NEW.support_email), '');
    NEW.sender := NULLIF(btrim(NEW.sender), '');
    NEW.site := NULLIF(rtrim(btrim(NEW.site), '/'), '');

    PERFORM public.refuse(
        CASE WHEN NEW.name = '' THEN '要填公司名稱' END,
        CASE WHEN NOT brand.domain_fits(NEW.domain) THEN '公司網域的格式不對，例：example.com' END,
        CASE WHEN NEW.support_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN '客服信箱的格式不對，例：support@example.com' END,
        CASE WHEN NEW.site !~* '^https?://[^/\s]+(/\S*)?$' THEN '站台網址要是 https:// 或 http:// 開頭的完整網址'
             WHEN TG_OP = 'UPDATE' AND NEW.site IS DISTINCT FROM OLD.site AND NULLIF(current_setting('app.account_id', true), '') IS NOT NULL
             THEN (SELECT f.reason || '：' || f.remedy FROM brand.address_fault(NEW.site) AS f WHERE f.is_shut) END,
        CASE WHEN NOT EXISTS (SELECT 1 FROM pg_timezone_names AS z WHERE z.name = NEW.time_zone) THEN '找不到這個時區，例：Asia/Taipei' END,
        CASE WHEN NEW.idle_minutes NOT BETWEEN 5 AND 1440 THEN '閒置登出要填 5 到 1440 分鐘' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION brand.check_brand() IS '公司資料寫進來之前（觸發器 brand_check）：不能寫的擋下，錯誤訊息是給使用者看的字；公司網域存小寫；站台網址最後的 / 拿掉；登入的人改站台網址時，最近一次檢查要進得了站台。';
