-- 這張表只增不改；唯一能刪的是刪除那一列（delete），刪掉就是復原那一則。其他的列刪了會連帶刪掉對話裡的東西，擋下
CREATE FUNCTION message.only_undo() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF (OLD.type)::text <> 'delete' THEN
        RAISE EXCEPTION '只能復原刪除' USING CONSTRAINT = 'message_undo_check';
    END IF;
    RETURN OLD;
END;
$$;

COMMENT ON FUNCTION message.only_undo() IS '刪 message 的一列之前（觸發器 message_only_undo）：只有刪除那一列（delete）可以刪，刪掉就是復原；其他的擋下（錯誤帶 message_undo_check 的名稱）。';
