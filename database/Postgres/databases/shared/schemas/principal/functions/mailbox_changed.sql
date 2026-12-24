-- 本人信箱換了：寄安全信到換之前的信箱，讓本人知道、換得回去
CREATE OR REPLACE FUNCTION principal.mailbox_changed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    before text := COALESCE(OLD.forward_to, OLD.email);
    after text := COALESCE(NEW.forward_to, NEW.email);
    token text;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM principal.principal AS x WHERE x.parent_nos[1] = (NEW.employee_no)::text AND (x.type)::text = 'password_changed') THEN
        RETURN NULL;
    END IF;
    token := access_key.note_mailbox((NEW.employee_no)::text, before);
    PERFORM mail.queue(a.address, 'account_mailbox_changed',
                       jsonb_build_object('name', NEW.name, 'actor', principal.actor_name(), 'address', principal.mask_address(after),
                                          'time', to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'), 'token', token))
       FROM (SELECT before AS address UNION SELECT m.email FROM access_key.mailbox_first((NEW.employee_no)::text) AS m) AS a
      WHERE lower(a.address) <> lower(after);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.mailbox_changed() IS '人員的本人信箱換掉之後（觸發器 principal_mailbox_changed）：設過密碼的人才寄；直接寄到這一次換之前的信箱，和 7 天內第一次換之前的信箱，不經過公司信箱的轉寄；信上寫誰換的、時間、換成哪一個（遮住中間），附「不是我」。';
