-- 刪掉一個自己開的資料夾時，它的子資料夾一起刪（子資料夾的子資料夾由同一個觸發器接著刪），移到它的規則一起刪；裡面的信由 letter_box 算在刪除的郵件
CREATE FUNCTION mail.drop_folder() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    DELETE FROM mail.mail WHERE type = 'folder' AND mail_id = OLD.id;
    DELETE FROM mail.mail WHERE type = 'rule' AND account_id = OLD.account_id AND headers #>> '{then,move}' = OLD.id::text;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION mail.drop_folder() IS '自己開的資料夾刪掉時（觸發器 mail_drop_folder），它的子資料夾和移到它的規則一起刪。';
