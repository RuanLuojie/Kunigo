-- 發公司信箱：申辦的人員新增時，照英文全名和公司網域給他公司信箱
CREATE OR REPLACE FUNCTION principal.issue_email() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.email := lower(replace(NEW.english_name, '.', '')) || '@' || (SELECT b.domain FROM brand.vw_brand AS b);
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION principal.issue_email() IS '申辦的人員新增時接成公司信箱：英文全名拿掉點、轉小寫＋@＋公司資料的公司網域；登入時輸入的信箱一律轉小寫比對，所以存小寫。';
