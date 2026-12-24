-- 記一次：一件事符合一條規則，讓規則數滿幾次
CREATE OR REPLACE FUNCTION detection_count.count_hit(rule integer, value text, item text, clears boolean, source text, trace text, event bigint) RETURNS bigint
    LANGUAGE sql
    AS $$
    INSERT INTO detection_count.detection_count (type, rule_id, value, item, clears, source, trace_id, event_id)
    VALUES ('hit', count_hit.rule, count_hit.value, count_hit.item, count_hit.clears, count_hit.source, count_hit.trace, count_hit.event)
    RETURNING id;
$$;

COMMENT ON FUNCTION detection_count.count_hit(integer, text, text, boolean, text, text, bigint) IS '一件事（event）符合一條規則（rule）時記一列，回那一列的編號：value 是分開數的那個值，item 是規則數幾個不同的時是哪一個，clears 是這件事讓之前的不算，source 是滿了會擋的對象，trace 是哪一次請求。';
