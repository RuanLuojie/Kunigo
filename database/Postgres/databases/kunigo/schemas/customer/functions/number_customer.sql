-- 客戶編號：新增客戶時接成 C-0001 的樣子，讓人用編號認客戶；聯絡人不佔號
CREATE OR REPLACE FUNCTION customer.number_customer() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.customer_no := coalesce(NEW.customer_no, (SELECT 'C-' || lpad(n.next, greatest(4, length(n.next)), '0') FROM (SELECT nextval('customer.customer_no_seq')::text AS next WHERE NEW.type = 'company') AS n));
    RETURN NEW;
END;
$$;
