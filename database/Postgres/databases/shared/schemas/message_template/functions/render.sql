-- 套上值：把 {{{代號}}} 換成這一封信的值
CREATE OR REPLACE FUNCTION message_template.render(body text, variables jsonb, is_html boolean) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    item record;
BEGIN
    FOR item IN SELECT key, value FROM jsonb_each_text(COALESCE(variables, '{}')) LOOP
        body := replace(body, '{{{' || item.key || '}}}', COALESCE(CASE WHEN is_html THEN message_template.html(item.value) ELSE item.value END, ''));
    END LOOP;
    RETURN regexp_replace(body, '\{\{\{[a-z_]+\}\}\}', '', 'g');
END;
$$;

COMMENT ON FUNCTION message_template.render(text, jsonb, boolean) IS '把 {{{代號}}} 換成 variables 裡同名的值，is_html 是真的時值先轉義；沒給值的換成空字串。';
