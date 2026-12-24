-- 第一次使用的規則：第一位管理員填的每一格哪裡要改
CREATE OR REPLACE FUNCTION principal.start_faults(company text, company_domain text, user_name text, user_email text, user_password text, again text, site text) RETURNS TABLE(field text, message text)
    LANGUAGE sql STABLE
    AS $$
    SELECT f.field, f.message
      FROM (VALUES ('brand.name', '要填公司名稱', btrim(COALESCE($1, '')) = ''),
                   ('brand.domain', '公司網域的格式不對，例：example.com', NOT brand.domain_fits(btrim($2))),
                   ('brand.site', '站台網址要是 https:// 或 http:// 開頭的完整網址', btrim(COALESCE($7, '')) !~* '^https?://[^/\s]+$'),
                   ('principal.name', '要填姓名', btrim(COALESCE($3, '')) = ''),
                   ('principal.email', '信箱的格式不對，例：you@example.com', btrim(COALESCE($4, '')) !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$')) AS f(field, message, wrong)
     WHERE f.wrong
    UNION ALL
    SELECT p.field, p.message FROM principal.password_faults($5, $6) AS p;
$$;

COMMENT ON FUNCTION principal.start_faults(text, text, text, text, text, text, text) IS '第一次使用填的每一格哪裡要改，一格一列：field 是那一格（寫進哪張表的哪一欄：brand.name、brand.domain、principal.name、principal.email；brand.site 是那時瀏覽器開的網址；兩格密碼是 password、again），前後的空白不算，message 是給他看的字；都對沒有列。';

GRANT EXECUTE ON FUNCTION principal.start_faults(text, text, text, text, text, text, text) TO kunigo;
