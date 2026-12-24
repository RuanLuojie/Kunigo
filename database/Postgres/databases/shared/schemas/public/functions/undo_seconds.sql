-- 復原的時間：做完一件能復原的事，畫面上留幾秒讓人按「復原」
CREATE OR REPLACE FUNCTION public.undo_seconds() RETURNS integer LANGUAGE sql IMMUTABLE AS $$ SELECT 10; $$;

COMMENT ON FUNCTION public.undo_seconds() IS '能復原的事，畫面上「復原」留幾秒；兩個庫、站台的畫面（brand.vw_brand 的 undo_seconds）都讀這一支。';
