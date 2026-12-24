-- 開始用了沒：建過第一位人員就是開始用了
CREATE OR REPLACE FUNCTION principal.is_started() RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT EXISTS (SELECT 1 FROM principal.principal AS u WHERE (u.type)::text = 'user');
$$;

COMMENT ON FUNCTION principal.is_started() IS '有沒有建過人員，停用、刪除的也算；沒有就是還沒做「第一次使用」。';
