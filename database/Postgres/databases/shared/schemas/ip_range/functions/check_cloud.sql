-- 雲端機房的檢查：編號要查得到、不能重複，沒給名稱的照 IP 資料填
CREATE OR REPLACE FUNCTION ip_range.check_cloud() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.source := 'cloud';
    NEW.name := COALESCE(NULLIF(NEW.name, ''), (SELECT r.name FROM ip_range.ip_range AS r WHERE (r.type)::text = 'network' AND r.asn = NEW.asn LIMIT 1));
    PERFORM public.refuse(CASE
        WHEN NEW.asn IS NULL THEN '網路編號要填數字，例：16509'
        WHEN EXISTS (SELECT 1 FROM ip_range.ip_range AS r WHERE (r.type)::text = 'cloud' AND r.asn = NEW.asn) THEN 'AS' || NEW.asn || ' 已經在清單上'
        WHEN NEW.name IS NULL THEN '找不到 AS' || NEW.asn || '，看一下編號對不對' END);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION ip_range.check_cloud() IS '新增一家雲端機房之前：編號要是數字、不能已經在清單上；沒給名稱的照 network 那幾段的名稱填，查不到就不收。';
