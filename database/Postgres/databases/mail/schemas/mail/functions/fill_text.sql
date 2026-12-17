-- 寫進、改一列之前（觸發器 mail_fill_text）：人員在 WebMail 寫的內文存在 html，純文字版 text 一律照 html 算（mail.plain），清單上內文的開頭、搜尋、回覆的原信、規則比對都照它
--   draft、signature、人員在 WebMail 寄的 mail：有 html 就照它算 text；signature 沒有字也沒有圖的，html 清空、text 是空字串（不帶簽名）
--   received：信只有 html 版、沒有純文字版時，text 照 html 算
CREATE FUNCTION mail.fill_text() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.html IS NOT NULL AND (NEW.type IN ('draft', 'signature') OR (NEW.type = 'mail' AND NEW.account_id IS NOT NULL)) THEN
        NEW.text := mail.plain(NEW.html);
    ELSIF NEW.html IS NOT NULL AND NEW.type = 'received' AND btrim(COALESCE(NEW.text, '')) = '' THEN
        NEW.text := mail.plain(NEW.html);
    END IF;

    IF NEW.type = 'signature' AND COALESCE(NEW.text, '') = '' AND COALESCE(NEW.html, '') !~* '<img\y' THEN
        NEW.html := NULL;
        NEW.text := '';
    END IF;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION mail.fill_text() IS '寫進、改一列之前（觸發器 mail_fill_text）：draft、signature、人員在 WebMail 寄的 mail 的 text 照 html 算（mail.plain）；received 只有 html 版時 text 照 html 算；沒有字也沒有圖的簽名清成空的。';
