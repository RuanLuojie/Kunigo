-- 補國家：每一筆有 IP 的紀錄，國家都照同一份資料查
CREATE OR REPLACE FUNCTION ip_range.set_country() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.country := ip_range.country_of(NEW.ip_address);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION ip_range.set_country() IS '一列寫進來之前（表要有 ip_address、country 兩欄）：country 換成照 ip_address 查到的國家。';
