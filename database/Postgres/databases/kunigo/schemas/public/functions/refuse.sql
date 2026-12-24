-- 擋下：把寫不進去的每一個原因一次說完，讓做的人知道改哪裡
CREATE OR REPLACE FUNCTION public.refuse(VARIADIC reasons text[]) RETURNS void
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF array_to_string(reasons, '') <> '' THEN
        RAISE EXCEPTION '%', array_to_string(reasons, '；');
    END IF;
END;
$$;

COMMENT ON FUNCTION public.refuse(text[]) IS '表的觸發器寫進一列之前呼叫：每一個參數是一個原因要給使用者看的字，對得上規則的是空的；有任何一個就擋下，錯誤訊息是每一個原因用「；」接起來。';
