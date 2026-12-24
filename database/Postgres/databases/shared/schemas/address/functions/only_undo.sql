-- 只能復原：剛刪掉的註冊用信箱過了時間不能拿回來
CREATE OR REPLACE FUNCTION address.only_undo() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM public.refuse(CASE WHEN OLD.created_at <= now() - make_interval(secs => public.undo_seconds()) THEN '超過 ' || public.undo_seconds() || ' 秒，無法復原；要用就重新建立' END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION address.only_undo() IS '刪 mailbox_delete 那一列之前（觸發器 address_only_undo）：刪掉它就是復原；過了 10 秒擋下，因為 Kunigo.EdgeJob 那時開始從 Cloudflare 刪掉它的轉寄規則。';
