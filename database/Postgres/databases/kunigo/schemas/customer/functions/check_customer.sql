-- 客戶的規則：名稱、來源、想做的項目要填對，名稱不能跟別的客戶一樣
CREATE OR REPLACE FUNCTION customer.check_customer() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.name := btrim(NEW.name);
    NEW.want := btrim(NEW.want);
    PERFORM public.refuse(
        CASE WHEN char_length(COALESCE(NEW.name, '')) NOT BETWEEN 1 AND 50 THEN '名稱要 1–50 個字' END,
        CASE WHEN NOT EXISTS (SELECT 1 FROM customer.customer s WHERE s.type = 'source' AND s.name = NEW.source) THEN '要選來源' END,
        CASE WHEN char_length(COALESCE(NEW.want, '')) NOT BETWEEN 1 AND 100 THEN '想做的項目要 1–100 個字' END,
        customer.name_taken(NEW.id, NEW.name));
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION customer.check_customer() IS '客戶（company）寫進來、改之前（觸發器 customer_check）：名稱、來源、想做的項目不對，或名稱跟還在的客戶一樣就擋下。';
