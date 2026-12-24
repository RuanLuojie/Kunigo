-- 群組人數上限：一個群組最多幾個人，自己算一個
CREATE OR REPLACE FUNCTION message.most_members() RETURNS integer LANGUAGE sql IMMUTABLE AS $$ SELECT 10 $$;

COMMENT ON FUNCTION message.most_members() IS '一個群組最多幾個人（自己算一個）；寫入時的檢查和新訊息的對話框都照它。';
