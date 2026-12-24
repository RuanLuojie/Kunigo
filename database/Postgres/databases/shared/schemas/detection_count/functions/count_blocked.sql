-- 又被擋一次：黑名單的一筆加一次，讓黑名單看得到擋了幾次、最後一次是什麼時候
CREATE OR REPLACE FUNCTION detection_count.count_blocked(block integer) RETURNS boolean
    LANGUAGE sql
    AS $$
    WITH counted AS (
        INSERT INTO detection_count.detection_count AS c (type, block_id, slot)
        VALUES ('blocked', count_blocked.block, date_bin('5 minutes', now(), '2000-01-01'))
        ON CONFLICT (block_id, slot) WHERE ((type)::text = 'blocked'::text) DO UPDATE SET amount = c.amount + 1
        RETURNING c.id, c.amount
    )
    SELECT c.amount = 1 AND NOT EXISTS (SELECT 1 FROM detection_count.detection_count AS o WHERE (o.type)::text = 'blocked' AND o.block_id = count_blocked.block AND o.id <> c.id) FROM counted AS c;
$$;

COMMENT ON FUNCTION detection_count.count_blocked(integer) IS '黑名單的一筆（block_list.id）又擋下一次：加在這 5 分鐘的那一列；回這是不是那一筆擋下的第一次。';
