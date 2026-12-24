-- 範例的值：範本頁的信和寄給自己的測試信用它套
CREATE OR REPLACE FUNCTION message_template.samples_of(letter text) RETURNS jsonb
    LANGUAGE sql STABLE
    AS $$
    SELECT jsonb_object_agg(f ->> 'code', f ->> 'sample') || '{"setup_code": "sample", "token": "sample"}'::jsonb
      FROM jsonb_array_elements(message_template.fields_of(letter)) AS f;
$$;

COMMENT ON FUNCTION message_template.samples_of(text) IS '一種信每個值的範例，{代號: 範例}；設定連結、「不是我」連結的代碼是假的。';
