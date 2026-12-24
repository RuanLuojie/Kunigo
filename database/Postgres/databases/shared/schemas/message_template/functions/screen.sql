-- 範本頁上的信：還沒儲存的內容和樣子也畫得出來
CREATE OR REPLACE FUNCTION message_template.screen(letter text, preview text, heading text, blocks jsonb, style jsonb) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT message_template.render(
               message_template.compose(d.frame, screen.heading, screen.preview, screen.blocks, screen.style -> 'common', screen.style -> 'welcome', message_template.fields_of(letter), true),
               message_template.samples_of(letter), true)
      FROM message_template.message_template AS d
     WHERE d.type = 'letter' AND d.code = letter AND d.is_default;
$$;

COMMENT ON FUNCTION message_template.screen(text, text, text, jsonb, jsonb) IS '範本頁中間那一封信的 HTML：值用範例，標出每一塊和每個值；style 是 {common, welcome} 兩份樣子；圖寫成 cid:<code>。';
