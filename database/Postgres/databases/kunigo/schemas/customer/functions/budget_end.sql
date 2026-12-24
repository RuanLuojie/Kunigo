-- 預算的數字：客戶頁用滑桿找預算在哪個範圍的客戶，從客戶講的字讀出最少、最多是多少元
CREATE OR REPLACE FUNCTION customer.budget_end(budget text, upper boolean) RETURNS bigint
    LANGUAGE sql IMMUTABLE
    AS $$
    WITH said AS (
        SELECT translate(budget, '０１２３４５６７８９．, ，', '0123456789.') AS words
    ), part AS (
        SELECT (m.found[1])::numeric AS amount, m.found[2] AS unit, m.seat
          FROM said, regexp_matches(said.words, '([0-9]+(?:\.[0-9]+)?)(萬|万|千|[kKwW])?', 'g') WITH ORDINALITY AS m(found, seat)
    ), amount AS (
        SELECT p.amount * CASE COALESCE(p.unit, (SELECT n.unit FROM part AS n WHERE n.seat > p.seat AND n.unit IS NOT NULL ORDER BY n.seat LIMIT 1))
                               WHEN '萬' THEN 10000 WHEN '万' THEN 10000 WHEN 'w' THEN 10000 WHEN 'W' THEN 10000
                               WHEN '千' THEN 1000 WHEN 'k' THEN 1000 WHEN 'K' THEN 1000 ELSE 1 END AS value
          FROM part AS p
    )
    SELECT (CASE WHEN count(*) = 0 THEN NULL
                 WHEN NOT upper AND (SELECT words FROM said) ~ '以內|以下|最多|不超過' THEN 0
                 WHEN upper AND (SELECT words FROM said) ~ '以上|起|至少' THEN 9000000000000000
                 ELSE LEAST(CASE WHEN upper THEN max(value) ELSE min(value) END, 9000000000000000) END)::bigint
      FROM amount;
$$;

COMMENT ON FUNCTION customer.budget_end(text, boolean) IS '客戶講的預算是多少元：upper 是 true 時是最多、false 時是最少；「10-20 萬」是 100000 和 200000，「30 萬以內」最少是 0，「5 萬以上」最多沒有上限（9000000000000000）；沒有數字是空的。';
