-- 現在符合規則條件的信：收件匣和自己開的資料夾裡、收到的信，照收到的先後；在哪一個信件匣照 vw_mail 算的
--   照呼叫的人的權限跑，Row-Level Security 一樣擋，只看得到自己的信
CREATE FUNCTION mail.rule_letters(terms jsonb) RETURNS SETOF uuid
    LANGUAGE sql STABLE
    AS $$
SELECT v.id
  FROM mail.vw_mail AS v
 WHERE v.type = 'received'
   AND (v.box = 'inbox' OR v.box ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
   AND mail.rule_fits(v.id, terms)
 ORDER BY v.created_at, v.id;
$$;

COMMENT ON FUNCTION mail.rule_letters(jsonb) IS '現在符合規則條件（terms 是規則的 headers 裡的 when）的信：收件匣和自己開的資料夾裡、收到的信。算符合幾封、套用到現在符合的信都用它。';
