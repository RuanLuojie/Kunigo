-- 規則的表單上「同時套用到現在符合的 N 封信」的 N：照表單上現在填的條件，數收件匣和自己開的資料夾裡符合的信
CREATE OR REPLACE FUNCTION mail.rule_count(terms jsonb) RETURNS integer
    LANGUAGE sql STABLE
    AS $$
SELECT (count(*))::integer FROM mail.rule_letters(terms);
$$;

COMMENT ON FUNCTION mail.rule_count(jsonb) IS '照規則的條件（terms，形狀同規則的 headers 裡的 when）數現在符合幾封信：收件匣和自己開的資料夾裡、收到的信；一個條件都沒填是 0。';
