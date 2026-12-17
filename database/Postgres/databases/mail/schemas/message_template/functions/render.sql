-- 把範本裡的 {{{名稱}}}、{{名稱}}、{名稱} 換成值（三種寫法都換，範本內文用三層大括號）；值原樣放進去、不轉義（有的值本身就是 HTML）；內文裡沒給值的 {{{名稱}}} 換成空字串
CREATE FUNCTION message_template.render(html text, variables jsonb) RETURNS text LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    item record;
BEGIN
    IF html IS NULL THEN
        RETURN NULL;
    END IF;
    FOR item IN SELECT key, value FROM jsonb_each_text(COALESCE(variables, '{}')) LOOP
        html := replace(html, '{{{' || item.key || '}}}', COALESCE(item.value, ''));
        html := replace(html, '{{' || item.key || '}}', COALESCE(item.value, ''));
        html := replace(html, '{' || item.key || '}', COALESCE(item.value, ''));
    END LOOP;
    RETURN regexp_replace(html, '\{\{\{?[A-Za-z0-9_]+(\|[^}]*)?\}?\}\}', '', 'g');
END;
$$;

COMMENT ON FUNCTION message_template.render(text, jsonb) IS '把範本裡的 {{{名稱}}}、{{名稱}}、{名稱} 換成 variables 裡同名的值（不轉義）；沒給值的 {{{名稱}}}、{{名稱}} 換成空字串。';
