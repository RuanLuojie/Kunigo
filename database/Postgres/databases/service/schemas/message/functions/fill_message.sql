-- 寫進一列之前補齊、擋下不能寫的：
--   改、刪、釘選、取消釘選：照那一則填群組和看得到的人；找不到那一則、改刪的不是自己傳的、改的不是字，就擋下
--   傳到群組的：照群組那一列填看得到的人；找不到群組就擋下
--   做這件事的人要在看得到的人裡面
-- 擋下時的錯誤帶著限制的名稱（message_*_check），站台照名稱寫給使用者看的字
CREATE FUNCTION message.fill_message() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target record;
BEGIN
    IF NEW.message_id IS NOT NULL THEN
        SELECT * INTO target FROM message.message WHERE id = NEW.message_id AND type IN ('text', 'photo', 'file', 'card');
        IF NOT FOUND THEN
            RAISE EXCEPTION '找不到這一則訊息' USING CONSTRAINT = 'message_target_check';
        END IF;
        IF NEW.type IN ('edit', 'delete') AND target.account_id IS DISTINCT FROM NEW.account_id THEN
            RAISE EXCEPTION '只能修改、刪除自己傳的訊息' USING CONSTRAINT = 'message_own_check';
        END IF;
        IF NEW.type = 'edit' AND target.type <> 'text' THEN
            RAISE EXCEPTION '圖片、文件、帳密不能修改' USING CONSTRAINT = 'message_edit_check';
        END IF;
        NEW.room_id := target.room_id;
        NEW.member_ids := target.member_ids;
    ELSIF NEW.room_id IS NOT NULL THEN
        SELECT * INTO target FROM message.message WHERE id = NEW.room_id AND type = 'group';
        IF NOT FOUND THEN
            RAISE EXCEPTION '找不到這個群組' USING CONSTRAINT = 'message_room_check';
        END IF;
        NEW.member_ids := target.member_ids;
    END IF;

    IF NEW.account_id IS NULL OR NOT (NEW.account_id = ANY (NEW.member_ids)) THEN
        RAISE EXCEPTION '不在這個對話裡' USING CONSTRAINT = 'message_member_check';
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION message.fill_message() IS '寫進一列之前（觸發器 message_fill）：改、刪、釘選照那一則填群組和看得到的人，傳到群組的照群組填；找不到、改刪別人的、改圖片文件帳密、做的人不在對話裡就擋下（錯誤帶 message_*_check 的名稱）。';
