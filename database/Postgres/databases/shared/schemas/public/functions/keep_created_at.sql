-- 保留建立時刻：改一列時建立時刻不會被蓋掉
CREATE OR REPLACE FUNCTION public.keep_created_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.created_at := OLD.created_at;
    RETURN NEW;
END;
$$;
