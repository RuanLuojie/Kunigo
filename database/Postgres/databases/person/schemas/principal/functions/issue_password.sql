-- 辦好（ready）、換新密碼（password）寫進來時，資料庫自己產生密碼，排信寄給本人：
--   密碼 20 字（大寫、小寫、數字、符號至少各一個；去掉易混淆的 0 O 1 l I），只存 bcrypt 的印鑑樣本
--   ready：還沒有密碼的人才發，另外產生加入碼（12 字分三段，只存雜湊），排歡迎信（account_welcome）
--   password：換一組新密碼，排「登入密碼已換新」（password_renewed）；那一列的 description 是信裡要多帶的變數（JSON，例：換新的原因 reason、reason_short）
--   換了密碼，password_changed_at 記成現在：之前登入的裝置要用新密碼重新登入
-- 密碼、加入碼只出現在這個函式裡和 mail 庫鎖住的信裡，不出現在任何 SQL 文字或紀錄
CREATE FUNCTION principal.issue_password() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target principal.principal%ROWTYPE;
    sets text[] := ARRAY['ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789', '!@#$%^&*-_=+?'];
    password text;
    join_code text;
    letter uuid := gen_random_uuid();
BEGIN
    SELECT * INTO target FROM principal.principal
     WHERE (type)::text = 'user' AND (employee_no)::text = NEW.parent_nos[1];
    IF NOT FOUND THEN
        RETURN NULL;
    END IF;
    IF (NEW.type)::text = 'ready' AND target.password_hash IS NOT NULL THEN
        RETURN NULL;
    END IF;

    -- 每一組至少一個，其餘從全部的字裡挑，再打亂
    SELECT string_agg(c, '' ORDER BY principal.gen_random_bytes(8))
      INTO password
      FROM (SELECT principal.random_text(s, 1) AS c FROM unnest(sets) AS s
            UNION ALL
            SELECT principal.random_text(array_to_string(sets, ''), 1) FROM generate_series(1, 20 - cardinality(sets))) AS x;

    UPDATE principal.principal
       SET password_hash = principal.crypt(password, principal.gen_salt('bf', 10)), password_changed_at = now()
     WHERE id = target.id;

    IF (NEW.type)::text = 'ready' THEN
        join_code := principal.random_text('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 12);
        INSERT INTO access_key.access_key (type, owner_no, code)
        VALUES ('join_code', target.employee_no, encode(principal.digest(join_code, 'sha256'), 'hex'));
        join_code := substr(join_code, 1, 4) || '-' || substr(join_code, 5, 4) || '-' || substr(join_code, 9, 4);
    END IF;

    -- 排信；信的編號記在這一列事件上，看得到這次的信寄出去了沒
    INSERT INTO mail.mail (id, recipients, template_id, template_variables, secret_plain)
    VALUES (letter, ARRAY[COALESCE(target.forward_to, target.email)::text],
            CASE WHEN (NEW.type)::text = 'ready' THEN 'account_welcome' ELSE 'password_renewed' END,
            jsonb_build_object('name', target.name, 'account', target.email, 'sent_at', to_char(now() AT TIME ZONE 'Asia/Taipei', 'YYYY-MM-DD HH24:MI'))
                || CASE WHEN (NEW.type)::text = 'password' AND NEW.description IS NOT NULL THEN (NEW.description)::jsonb ELSE '{}'::jsonb END,
            jsonb_strip_nulls(jsonb_build_object('password', password, 'join_code', join_code))::text);
    UPDATE principal.principal SET mail_id = letter WHERE id = NEW.id;
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION principal.issue_password() IS '辦好（ready）、換新密碼（password）寫進來時，產生密碼（和辦好時的加入碼）、存 bcrypt 印鑑樣本、排歡迎信或「登入密碼已換新」。';
