-- 種類：黑名單能擋的每一種，畫面上的名稱和值的例子
CREATE OR REPLACE FUNCTION block_list.kind(only_code text) RETURNS TABLE(code text, name text, example text)
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT k.code, k.name, k.example
      FROM (VALUES ('ip', 'IP', '203.0.113.7'), ('network', '網段', '203.0.113.0/24'), ('account', '帳號', '99050101'), ('target', '信箱', 'name@example.com'), ('email_domain', '信箱網域', 'example.com'),
                   ('country', '國家', 'US'), ('user_agent', '瀏覽器識別字', 'sqlmap/1.8'), ('path', '路徑', '/xmlrpc.php'),
                   ('sender', '寄件人信箱', NULL), ('sender_domain', '寄件人網域', NULL)) AS k(code, name, example)
     WHERE k.code = only_code OR (only_code IS NULL AND k.example IS NOT NULL);
$$;

COMMENT ON FUNCTION block_list.kind(text) IS '黑名單的種類（block_list.type）：畫面上的名稱 name、格式不對時寫的例子 example；給一個代碼只回那一種，空的回手動能選的每一種；照規則才會有的種類沒有例子。';
