-- 登入頁的路徑：讓 Cloudflare 的速率限制知道要看哪一個路徑
CREATE OR REPLACE FUNCTION firewall.set_login(login_path text) RETURNS void
    LANGUAGE sql
    AS $$
    INSERT INTO firewall.firewall (type, path)
    SELECT 'login', login_path
     WHERE login_path IS DISTINCT FROM (SELECT f.path FROM firewall.firewall AS f WHERE f.type = 'login' ORDER BY f.id DESC LIMIT 1);
$$;

COMMENT ON FUNCTION firewall.set_login(text) IS '站台啟動時說登入頁在哪個路徑（例：/AbCdEf1234/GhIjKl5678）；跟上一次一樣就不寫。';

GRANT EXECUTE ON FUNCTION firewall.set_login(text) TO kunigo;
