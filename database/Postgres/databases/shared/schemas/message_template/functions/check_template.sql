-- 範本的規則：寫進來之前擋下寄出去會壞、收信的人用不了的
CREATE OR REPLACE FUNCTION message_template.check_template() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    letter message_template.message_template%ROWTYPE;
    known text[];
    reasons text[] := '{}';
BEGIN
    IF NEW.type = 'letter' AND COALESCE(NEW.code, '') = '' THEN
        NEW.name := btrim(regexp_replace(COALESCE(NEW.name, ''), '\s+', ' ', 'g'));
        PERFORM public.refuse(CASE WHEN NEW.name = '' THEN '名稱要 1–50 個字' END);
        SELECT 'own-' || NEW.id, true, 1000 + NEW.id, b.note, b.frame, b.fields, b.needs, b.level,
               COALESCE(NEW.title, replace(b.title, '{{{letter}}}', NEW.name)), COALESCE(NEW.preview, replace(b.preview, '{{{letter}}}', NEW.name)), COALESCE(NEW.heading, replace(b.heading, '{{{letter}}}', NEW.name)),
               COALESCE(NEW.blocks, replace(b.blocks::text, '{{{letter}}}', substring(to_jsonb(NEW.name)::text FROM '^"(.*)"$'))::jsonb)
          INTO NEW.code, NEW.is_default, NEW.position, NEW.note, NEW.frame, NEW.fields, NEW.needs, NEW.level, NEW.title, NEW.preview, NEW.heading, NEW.blocks
          FROM message_template.message_template AS b
         WHERE b.type = 'blank';
    ELSIF NEW.type = 'letter' AND NOT NEW.is_default THEN
        SELECT NULL, NULL, NULL, NULL, NULL, NULL, NULL INTO NEW.name, NEW.position, NEW.note, NEW.frame, NEW.fields, NEW.needs, NEW.level;
    END IF;

    IF NEW.type IN ('letter', 'test') THEN
        SELECT * INTO letter FROM message_template.message_template AS t WHERE t.type = 'letter' AND t.code = NEW.code AND t.is_default;
        IF NEW.is_default THEN
            letter := NEW;
        END IF;
        PERFORM public.refuse(CASE WHEN letter.code IS NULL THEN '沒有這一種信' END);
        NEW.title := btrim(regexp_replace(COALESCE(NEW.title, ''), '\s+', ' ', 'g'));
        NEW.preview := btrim(regexp_replace(COALESCE(NEW.preview, ''), '\s+', ' ', 'g'));
        NEW.heading := btrim(regexp_replace(COALESCE(NEW.heading, ''), '\s+', ' ', 'g'));
        NEW.blocks := COALESCE(NEW.blocks, '[]'::jsonb);
        known := ARRAY(SELECT f ->> 'code' FROM jsonb_array_elements(letter.fields) AS f) || ARRAY['company', 'support', 'site', 'product'];

        reasons := ARRAY[
            CASE WHEN NEW.title = '' THEN '要填主旨' END,
            CASE WHEN char_length(regexp_replace(NEW.title, '\{\{\{[a-z_]+\}\}\}', '', 'g')) > 200 OR char_length(NEW.title) > 255 THEN '主旨最多 200 個字' END,
            CASE WHEN char_length(NEW.preview) > 300 THEN '預覽文字最多 300 個字' END,
            CASE WHEN NEW.heading = '' THEN '要填信最上面的標題' END,
            CASE WHEN char_length(NEW.heading) > 100 THEN '信最上面的標題最多 100 個字' END,
            CASE WHEN NOT EXISTS (SELECT 1 FROM jsonb_path_query(NEW.blocks, 'strict $.**.text') AS t WHERE btrim(t #>> '{}') <> '') AND NOT EXISTS (SELECT 1 FROM jsonb_path_query(NEW.blocks, 'strict $.**.field')) THEN '信裡沒有內容' END,
            CASE WHEN jsonb_array_length(NEW.blocks) > 60 THEN '一封信最多 60 塊' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b WHERE COALESCE(b ->> 'type', '') NOT IN ('title', 'text', 'button', 'table', 'image', 'line') OR COALESCE(b ->> 'align', 'left') NOT IN ('left', 'center', 'right')) THEN '有一塊不是這裡能放的' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b WHERE b ->> 'type' = 'button' AND btrim(COALESCE(b ->> 'text', '')) = '') THEN '按鈕要寫字' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b WHERE b ->> 'type' = 'button' AND COALESCE(b ->> 'to', '') = '') THEN '按鈕要選連結目標' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b WHERE b ->> 'type' = 'table' AND jsonb_array_length(COALESCE(b -> 'rows', '[]'::jsonb)) = 0) THEN '資料表至少要一列' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b CROSS JOIN LATERAL jsonb_array_elements(COALESCE(b -> 'rows', '[]'::jsonb)) AS r WHERE b ->> 'type' = 'table' AND btrim(COALESCE(r ->> 'name', '')) = '') THEN '資料表的每一列要有名稱' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b WHERE b ->> 'type' = 'image' AND NOT EXISTS (SELECT 1 FROM message_template.message_template AS i WHERE i.type = 'image' AND i.code = b ->> 'code')) THEN '圖片要放一張圖' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(NEW.blocks) AS b WHERE b ->> 'type' = 'image' AND NOT (COALESCE(b ->> 'width', '') ~ '^\d{2,3}$' AND (b ->> 'width')::integer BETWEEN 20 AND 600)) THEN '圖片的寬度要 20–600' END,
            CASE WHEN letter.needs = 'setup' AND NOT EXISTS (SELECT 1 FROM jsonb_path_query(NEW.blocks, 'strict $.**.to') AS t WHERE t #>> '{}' = 'setup') THEN '少了到「設定密碼」的按鈕或連結，收信的人沒辦法設密碼' END,
            CASE WHEN letter.needs = 'not_me' AND NOT EXISTS (SELECT 1 FROM jsonb_path_query(NEW.blocks, 'strict $.**.to') AS t WHERE t #>> '{}' = 'not_me') THEN '少了到「不是我」的按鈕或連結，收信的人沒辦法登出別人的裝置' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_path_query(NEW.blocks, 'strict $.**.to') AS t WHERE t #>> '{}' NOT IN ('', 'site', 'support', 'url', COALESCE(letter.needs, 'url'))) THEN '這一種信沒有這個連結' END,
            CASE WHEN EXISTS (SELECT 1 FROM jsonb_path_query(NEW.blocks, 'strict $.**.field') AS f WHERE NOT (f #>> '{}') = ANY (known))
                   OR EXISTS (SELECT 1 FROM regexp_matches(NEW.title || NEW.preview, '\{\{\{([a-z_]+)\}\}\}', 'g') AS f(name) WHERE NOT f.name[1] = ANY (known)) THEN '這一種信沒有這個值' END];
    END IF;

    IF NEW.type IN ('style', 'test') THEN
        SELECT reasons || array_agg(f.reason) INTO reasons
          FROM jsonb_each(CASE NEW.type WHEN 'test' THEN NEW.style ELSE jsonb_build_object(NEW.code, NEW.style) END) AS p(code, style)
         CROSS JOIN LATERAL jsonb_to_record(p.style) AS s(logo text, picture text, header text, background text, paper text, panel text, text text, link text, button text, size text, radius text, product text, footer jsonb)
         CROSS JOIN LATERAL (
            SELECT CASE p.code WHEN 'common' THEN concat_ws('', s.header, s.background, s.paper, s.text, s.link, s.button) ~ '^(#[0-9a-f]{6}){6}$'
                                          ELSE concat_ws('', s.background, s.panel, s.text, s.button) ~ '^(#[0-9a-f]{6}){4}$' END AS is_hex,
                   EXISTS (SELECT 1 FROM message_template.message_template AS i WHERE i.type = 'image' AND i.code = COALESCE(s.logo, s.picture)) AS has_image) AS v
         CROSS JOIN LATERAL unnest(CASE p.code
            WHEN 'common' THEN ARRAY[
                CASE WHEN NOT v.is_hex THEN '顏色要寫成 # 加 6 碼，例：#2c5fa8' END,
                CASE WHEN v.is_hex THEN CASE WHEN public.contrast(s.text, s.paper) < 4.5 THEN '文字的顏色在信紙上看不清楚' END END,
                CASE WHEN v.is_hex THEN CASE WHEN public.contrast(s.link, s.paper) < 4.5 THEN '連結的顏色在信紙上看不清楚' END END,
                CASE WHEN COALESCE(s.size, '') !~ '^1[3-8]$' THEN '文字的大小要 13–18' END,
                CASE WHEN COALESCE(s.radius, '') !~ '^(\d|1\d|2[0-4])$' THEN '按鈕的圓角要 0–24' END,
                CASE WHEN char_length(btrim(COALESCE(s.product, ''))) NOT BETWEEN 1 AND 50 THEN '站台稱呼要 1–50 個字' END,
                CASE WHEN s.logo IS NOT NULL AND NOT v.has_image THEN '標誌要放一張圖' END,
                CASE WHEN EXISTS (SELECT 1 FROM jsonb_path_query(s.footer, 'strict $.**.field') AS f WHERE f #>> '{}' NOT IN ('company', 'support', 'site', 'product')) THEN '頁尾沒有這個值' END,
                CASE WHEN EXISTS (SELECT 1 FROM jsonb_path_query(s.footer, 'strict $.**.to') AS t WHERE t #>> '{}' NOT IN ('', 'site', 'support', 'url')) THEN '頁尾沒有這個連結' END]
            WHEN 'welcome' THEN ARRAY[
                CASE WHEN NOT v.is_hex THEN '顏色要寫成 # 加 6 碼，例：#2c5fa8' END,
                CASE WHEN v.is_hex THEN CASE WHEN public.contrast(s.text, s.panel) < 4.5 THEN '文字的顏色在面板上看不清楚' END END,
                CASE WHEN s.picture IS NOT NULL AND NOT v.has_image THEN '左邊要放一張圖' END]
            ELSE ARRAY['沒有這一份樣子'] END) AS f(reason);
    END IF;

    reasons := reasons || CASE WHEN EXISTS (SELECT 1 FROM jsonb_path_query(jsonb_build_array(NEW.blocks, NEW.style), 'strict $.** ? (@.to == "url")') AS u
                                             WHERE COALESCE(u ->> 'url', '') !~* '^(https?://[^\s/]+\S*|mailto:[^\s@]+@[^\s@]+)$') THEN '網址要是 http、https、mailto 開頭' END;

    IF NEW.type = 'image' THEN
        reasons := ARRAY[
            CASE WHEN NOT (NEW.content_type = 'image/png' AND substring(NEW.content FROM 1 FOR 8) = '\x89504e470d0a1a0a'
                           OR NEW.content_type = 'image/jpeg' AND substring(NEW.content FROM 1 FOR 3) = '\xffd8ff'
                           OR NEW.content_type = 'image/gif' AND substring(NEW.content FROM 1 FOR 4) = '\x47494638') THEN '要放圖檔（PNG、JPG、WebP、SVG、GIF）' END,
            CASE WHEN NOT NEW.is_default AND octet_length(NEW.content) > 1048576 THEN '一張圖最大 1 MB' END,
            CASE WHEN NOT COALESCE(NEW.width BETWEEN 1 AND 4000 AND NEW.height BETWEEN 1 AND 4000 AND NEW.tone ~ '^#[0-9a-f]{6}$', false) THEN '這張圖讀不出來，換一張' END];
    END IF;

    IF array_to_string(reasons, '') <> '' THEN
        PERFORM public.refuse(CASE NEW.type WHEN 'image' THEN '' WHEN 'style' THEN CASE NEW.code WHEN 'common' THEN '整封信：' ELSE '歡迎信的整封信：' END ELSE letter.name || '：' END || array_to_string(reasons, '、'));
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION message_template.check_template() IS '範本寫進來之前（觸發器 message_template_check）：沒給代碼的信是新增一封，照名稱給代碼、帶好 blank 那一列的內容，是這一種信的第一版；主旨、標題、內容要有；顏色要看得清楚；設定密碼、不是我的連結不能少；值、連結、圖要是有的；網址只收 http、https、mailto；圖照檔頭認格式。每一個原因一次說完，前面寫是哪一封。';
