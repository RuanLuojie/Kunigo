-- 一種信能插入的值：這一種信自己的，加上每一種信都有的公司資料和站台稱呼
CREATE OR REPLACE FUNCTION message_template.fields_of(letter text) RETURNS jsonb
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE((SELECT t.fields FROM message_template.message_template AS t WHERE t.type = 'letter' AND t.code = letter AND t.is_default), '[]'::jsonb)
           || jsonb_build_array(
                jsonb_build_object('code', 'company', 'name', '公司名稱', 'sample', COALESCE((SELECT b.name FROM brand.vw_brand AS b), '')),
                jsonb_build_object('code', 'support', 'name', '客服信箱', 'sample', COALESCE((SELECT b.support_email FROM brand.vw_brand AS b), '')),
                jsonb_build_object('code', 'site', 'name', '站台網址', 'sample', COALESCE((SELECT b.site FROM brand.vw_brand AS b), '')),
                jsonb_build_object('code', 'product', 'name', '站台稱呼', 'sample', (SELECT s.style ->> 'product' FROM message_template.message_template AS s WHERE s.type = 'style' AND s.code = 'common' ORDER BY s.id DESC LIMIT 1)));
$$;

COMMENT ON FUNCTION message_template.fields_of(text) IS '一種信能插入的值，一個一項：code、name、sample（公司資料是現在的值，其他是範例）、mono、mail。';
