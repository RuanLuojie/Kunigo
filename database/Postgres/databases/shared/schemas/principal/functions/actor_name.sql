-- 誰做的：安全信上寫是哪一位做了這件事
CREATE OR REPLACE FUNCTION principal.actor_name() RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE((SELECT (u.name)::text FROM principal.principal AS u WHERE (u.type)::text = 'user' AND u.id = NULLIF(current_setting('app.account_id', true), '')::integer), '—');
$$;

COMMENT ON FUNCTION principal.actor_name() IS '現在登入的人（連線設定 app.account_id）的姓名；不是登入的人做的是「—」。';
