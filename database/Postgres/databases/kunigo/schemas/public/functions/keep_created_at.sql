-- 保留建立時間：更新一列時建立的時刻不被改掉
CREATE OR REPLACE FUNCTION public.keep_created_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.created_at := OLD.created_at;
    RETURN NEW;
END;
$$;
