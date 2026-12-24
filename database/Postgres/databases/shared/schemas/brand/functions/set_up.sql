-- 第一次使用的公司資料：讓第一位管理員不用另外填信和畫面上寫的公司
CREATE OR REPLACE FUNCTION brand.set_up(company text, company_domain text, support text, site text) RETURNS void
    LANGUAGE sql
    AS $$
    INSERT INTO brand.brand (name, domain, support_email, sender, site)
    VALUES (company, lower(company_domain), lower(support), format('%s <noreply@%s>', company, lower(company_domain)), set_up.site);
$$;

COMMENT ON FUNCTION brand.set_up(text, text, text, text) IS '第一次使用時寫公司資料：公司名稱、公司網域、客服信箱、站台網址，通知信的寄件人是「公司名稱 <noreply@公司網域>」。';
