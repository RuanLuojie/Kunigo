-- 規則的紀錄：管理員新增、修改、刪除了哪一條，在監控台設定的「防火牆」記一筆
CREATE OR REPLACE FUNCTION detection_rule.log_rule() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.log_change('service', 'rules', '防火牆', CASE TG_OP WHEN 'INSERT' THEN 'create' WHEN 'DELETE' THEN 'delete' ELSE 'update' END, c.changes)
       FROM (SELECT jsonb_agg(jsonb_build_object('name', n.name, 'from', COALESCE(n.before, ''), 'to', COALESCE(n.after, '')) ORDER BY n.seat) AS changes
               FROM (SELECT detection_rule.names() AS names) AS one
               LEFT JOIN LATERAL detection_rule.texts(to_jsonb(OLD), one.names) AS o ON TG_OP <> 'INSERT'
               LEFT JOIN LATERAL detection_rule.texts(to_jsonb(NEW), one.names) AS t ON TG_OP <> 'DELETE'
              CROSS JOIN LATERAL (VALUES (1, '規則', OLD.title, NEW.title),
                                         (2, COALESCE(NEW.title, OLD.title) || '的條件', OLD.condition, NEW.condition),
                                         (3, COALESCE(NEW.title, OLD.title) || '的觸發次數', o.count_text, t.count_text),
                                         (4, COALESCE(NEW.title, OLD.title) || '的封鎖對象', o.group_text, t.group_text),
                                         (5, COALESCE(NEW.title, OLD.title) || '的處理方式', o.does_text, t.does_text)) AS n(seat, name, before, after)
              WHERE n.before IS DISTINCT FROM n.after) AS c
      WHERE c.changes IS NOT NULL;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION detection_rule.log_rule() IS '登入的人新增、修改、刪除一條規則時記一筆紀錄，寫哪幾樣從什麼改成什麼；沒有改到的不記。';
