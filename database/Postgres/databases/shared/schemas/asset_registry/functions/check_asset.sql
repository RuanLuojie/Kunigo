-- 目錄的規則：功能選單的一個目錄或畫面能不能這樣放、這樣寫，新的排到同一層最後
CREATE OR REPLACE FUNCTION asset_registry.check_asset() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    guarded boolean;
    branch text[];
    folder boolean := NEW.type IN ('module', 'group');
    page boolean := NEW.type = 'page';
    misplaced boolean;
BEGIN
    PERFORM public.refuse(CASE WHEN NEW.type <> OLD.type THEN '這一項已經不存在，重新整理後再看' END);
    SELECT v.is_guarded, v.branch_codes::text[] INTO guarded, branch FROM asset_registry.vw_asset_registry AS v WHERE v.type = 'catalog' AND v.asset_id = OLD.id AND v.page_id IS NULL;
    IF NOT folder AND NOT page THEN
        RETURN NEW;
    END IF;

    NEW.title := btrim(NEW.title);
    NEW.icon := NULLIF(btrim(NEW.icon), '');
    NEW.url := NULLIF(btrim(NEW.url), '');
    NEW.code := NULLIF(btrim(NEW.code), '');
    NEW.parent_code := NULLIF(NEW.parent_code, '');
    NEW.short_title := CASE WHEN NEW.type = 'module' THEN left(NEW.title, 10) END;
    IF folder AND NEW.code IS NULL THEN
        NEW.code := 'folder-' || left(replace(gen_random_uuid()::text, '-', ''), 8);
    END IF;
    misplaced := COALESCE(NEW.parent_code = ANY (branch), false)
              OR (NEW.type = 'module') IS DISTINCT FROM (NEW.parent_code IS NULL)
              OR NEW.parent_code IS NOT NULL AND NOT EXISTS (SELECT 1 FROM asset_registry.asset_registry AS o WHERE o.type IN ('module', 'group') AND o.code = NEW.parent_code);

    PERFORM public.refuse(
        CASE WHEN NEW.title = '' THEN '名稱要 1–100 個字' END,
        CASE WHEN NEW.icon !~ '^[a-z0-9]+(-[a-z0-9]+)*$' THEN '圖示要是 Lucide 的英文名稱' END,
        CASE WHEN misplaced THEN CASE WHEN page THEN '要選目錄' ELSE '畫面放到畫面或目錄上，目錄放到同一層的目錄上' END END,
        CASE WHEN page AND NEW.url !~ '^[A-Za-z][A-Za-z0-9]*/[A-Za-z][A-Za-z0-9]*$' THEN '網址要寫成「控制器/動作」，例：Mail/Index' END,
        CASE WHEN page AND NEW.code !~ '^[a-z0-9-]+$' THEN '權限 ID 只能用小寫英文、數字和 -，最多 50 個字' END,
        CASE WHEN page AND char_length(NEW.code) + (SELECT max(char_length(b.url) - char_length(NEW.url)) FROM asset_registry.asset_registry AS b WHERE b.type = 'component' AND split_part(b.url, '.', 1) = NEW.url) > 50 THEN '權限 ID 加上按鈕的代號超過 50 個字，權限 ID 短一點' END,
        CASE WHEN page AND NEW.is_active AND (NEW.url IS NULL OR NEW.code IS NULL) THEN '填好網址和權限 ID 才能顯示' END,
        CASE WHEN guarded AND (NOT NEW.is_active OR NEW.parent_code IS DISTINCT FROM OLD.parent_code OR NEW.url IS DISTINCT FROM OLD.url) THEN '目錄管理和角色要一直進得來，它們和它們的上一層不能隱藏、移除、搬到別的目錄，網址也不能改' END);

    IF NEW.sort_order IS NULL THEN
        SELECT COALESCE(max(o.sort_order), 0) + 1 INTO NEW.sort_order
          FROM asset_registry.asset_registry AS o
         WHERE o.type IN ('module', 'group', 'page') AND o.parent_code IS NOT DISTINCT FROM NEW.parent_code AND o.id IS DISTINCT FROM NEW.id;
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION asset_registry.check_asset() IS '功能選單的目錄、畫面寫進來之前（觸發器 asset_registry_check）：不能寫的擋下，錯誤訊息是給使用者看的字；沒給代碼的目錄發一個，沒給順序的排到同一層最後，模組的簡稱取名稱前 10 個字。';
