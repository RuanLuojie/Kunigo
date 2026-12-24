-- 寄一封給自己：把範本頁上現在的樣子排進去寄到自己的本人信箱
CREATE OR REPLACE FUNCTION message_template.send_test() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    address text := (SELECT p.forward_to FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND p.employee_no = NEW.saver_no);
    samples jsonb := message_template.samples_of(NEW.code) || jsonb_build_object('product', NEW.style #>> '{common,product}');
BEGIN
    PERFORM public.refuse(CASE WHEN COALESCE(address, '') = '' THEN '你還沒有本人信箱，請管理員在人員填上' END);
    PERFORM mail.queue(address, NULL, samples, NULL, '測試：' || NEW.title,
                       (SELECT message_template.compose(d.frame, NEW.heading, NEW.preview, NEW.blocks, NEW.style -> 'common', NEW.style -> 'welcome', d.fields, false)
                          FROM message_template.message_template AS d WHERE d.type = 'letter' AND d.code = NEW.code AND d.is_default));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION message_template.send_test() IS '一列 test 寫進來時，把那一列的內容和樣子套上範例的值，排一封「測試：<主旨>」到寫的人的本人信箱；沒有本人信箱就擋下。';
