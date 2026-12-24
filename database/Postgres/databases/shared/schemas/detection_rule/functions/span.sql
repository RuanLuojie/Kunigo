-- 多久：秒數換成人看的單位，表單和清單寫同一個
CREATE OR REPLACE FUNCTION detection_rule.span(seconds integer) RETURNS TABLE(amount integer, unit integer, text text)
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT seconds / u.unit, u.unit, seconds / u.unit || ' ' || u.name
      FROM (VALUES (86400, '天'), (3600, '小時'), (60, '分鐘'), (1, '秒')) AS u(unit, name)
     WHERE seconds % u.unit = 0
     ORDER BY u.unit DESC
     LIMIT 1;
$$;

COMMENT ON FUNCTION detection_rule.span(integer) IS '一段秒數用除得盡的最大單位寫：amount 幾個、unit 一個單位幾秒、text 畫面上的字（例：15 分鐘）；空的沒有列。';

GRANT EXECUTE ON FUNCTION detection_rule.span(integer) TO kunigo;
