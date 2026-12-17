-- 建立的時刻只寫一次：新增交給欄位的 DEFAULT，更新時把原值帶回來。
CREATE FUNCTION vault_entry.keep_created_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.created_at := OLD.created_at;
    RETURN NEW;
END;
$$;

