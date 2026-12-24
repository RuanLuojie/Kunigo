-- 還剩幾次：一次打錯密碼之後，再打錯幾次就會被擋
CREATE OR REPLACE FUNCTION detection_count.left_of(ticket text) RETURNS integer
    LANGUAGE sql STABLE
    AS $$
    SELECT (min(GREATEST(r.max_count - t.n, 0)))::integer
      FROM event_log.event_log AS e
      JOIN detection_count.detection_count AS c ON (c.type)::text = 'hit' AND c.event_id = e.id AND NOT c.clears
      JOIN detection_rule.vw_detection_rule AS r ON r.id = c.rule_id AND r.blocks
     CROSS JOIN LATERAL detection_count.tally(c.id) AS t
     WHERE (e.type)::text = 'login_failed' AND (e.device)::text = left_of.ticket;
$$;

COMMENT ON FUNCTION detection_count.left_of(text) IS '一次沒過的登入（票的編號 ticket）符合的規則裡，會擋的那幾條最少再幾次就滿；沒有這種規則是空的。';
