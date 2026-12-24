-- 一次登入過不過：給登入、我的裝置、安全信同一個答案
CREATE OR REPLACE FUNCTION access_key.judge_ticket(ticket_id integer) RETURNS TABLE(step text, answer text, remaining integer, minutes integer)
    LANGUAGE plpgsql STABLE ROWS 1
    SET plan_cache_mode = force_generic_plan
    AS $$
BEGIN
    RETURN QUERY
    SELECT s.step, r.answer, w.remaining, w.minutes
      FROM access_key.access_key AS t
      LEFT JOIN LATERAL (SELECT h.step AS held, h.minutes, CASE WHEN h.step IS NULL AND (t.revoked_by)::text = 'wrong' THEN detection_count.left_of((t.code)::text) END AS remaining
                           FROM (SELECT 1) AS one LEFT JOIN access_key.held_now((t.owner_no)::text, (t.email)::text, false) AS h ON true) AS w ON (t.revoked_by)::text IN ('wrong', 'locked')
     CROSS JOIN LATERAL (SELECT EXISTS (SELECT 1 FROM access_key.approval_of((t.owner_no)::text) AS a WHERE a.target_code = (t.code)::text AND a.counts) AS approved,
                                EXISTS (SELECT 1 FROM access_key.approval_of((t.owner_no)::text) AS a WHERE a.target_code = (t.code)::text AND NOT a.counts AND a.answer_number IS NOT NULL) AS mismatch) AS h
     CROSS JOIN LATERAL (SELECT x.answer
                           FROM (VALUES (1, 'mismatch', h.mismatch AND NOT h.approved),
                                        (2, COALESCE(w.held, CASE (t.revoked_by)::text WHEN 'locked' THEN 'lifted' ELSE (t.revoked_by)::text END), t.revoked_by IS NOT NULL),
                                        (3, 'revoked', EXISTS (SELECT 1 FROM access_key.access_key AS v WHERE (v.type)::text = 'revoke' AND (v.target_code)::text = (t.code)::text)),
                                        (4, 'passed', true)) AS x(sort, answer, holds)
                          WHERE x.holds ORDER BY x.sort LIMIT 1) AS r
     CROSS JOIN LATERAL (SELECT CASE WHEN r.answer <> 'passed' THEN 'login'
                                     WHEN h.approved OR access_key.is_known((t.owner_no)::text, t.ip_address, t.device_hash, t.id) THEN 'done'
                                     WHEN NOT EXISTS (SELECT 1 FROM access_key.approval_of((t.owner_no)::text) AS a WHERE a.counts) THEN 'join'
                                     ELSE 'pending' END AS step) AS s
     WHERE t.id = judge_ticket.ticket_id AND (t.type)::text = 'login';
END;
$$;

COMMENT ON FUNCTION access_key.judge_ticket(integer) IS '一次登入（access_key 的 id）的答案：step 是 done（放行）、pending（等核准）、join（這個人從沒有裝置加入過）、login（沒過）；answer 是 passed 或沒過的原因，打錯密碼之後黑名單擋著這個帳號的寫 blocked、locked，鎖過、現在到期或解除了的是 lifted；remaining 是打錯密碼時再幾次就會被防火牆擋，沒有規則在數的是空的；minutes 是黑名單再幾分鐘到期。核准、撤銷從 access_key 的事件列算。';
