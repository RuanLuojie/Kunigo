-- 客戶編號只給客戶：新增時接成 C-0001 的樣子，聯絡人不佔號。
CREATE FUNCTION customer.number_customer() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.customer_no := coalesce(NEW.customer_no, (SELECT 'C-' || lpad(nextval('customer.customer_no_seq')::text, 4, '0') WHERE NEW.type = 'company'));
    RETURN NEW;
END;
$$;

