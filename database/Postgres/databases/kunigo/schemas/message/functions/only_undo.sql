-- 只能復原：訊息只能刪掉刪除那一列，讓刪掉的那一則回來，其他的擋下
CREATE OR REPLACE FUNCTION message.only_undo() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    PERFORM public.refuse(CASE WHEN (OLD.type)::text <> 'delete' THEN '只能復原刪除' END);
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION message.only_undo() IS '刪 message 的一列之前（觸發器 message_only_undo）：只有刪除那一列（delete）可以刪，刪掉就是復原；其他的擋下。';
