-- 發一組新的加入碼給一個人：這個人舊的、還沒用過、還沒到期的加入碼一起失效（到期時間寫成現在），再寫一筆新的（只存雜湊）
-- 回傳加入碼本身（XXXX-XXXX-XXXX），只有這一次拿得到
CREATE FUNCTION access_key.issue_join_code(owner text, expires timestamp with time zone) RETURNS text
    LANGUAGE plpgsql
    AS $$
DECLARE
    letters text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    plain text;
BEGIN
    UPDATE access_key.access_key AS j
       SET expires_at = now()
     WHERE (j.type)::text = 'join_code' AND (j.owner_no)::text = owner
       AND COALESCE(j.expires_at, 'infinity'::timestamp with time zone) > now()
       AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS u WHERE (u.type)::text = 'approve' AND (u.approved_by)::text = (j.code)::text);

    SELECT string_agg(substr(letters, (get_byte(access_key.gen_random_bytes(1), 0) % length(letters)) + 1, 1), '')
      INTO plain
      FROM generate_series(1, 12);

    INSERT INTO access_key.access_key (type, owner_no, code, expires_at)
    VALUES ('join_code', owner, encode(access_key.digest(plain, 'sha256'), 'hex'), expires);

    RETURN substr(plain, 1, 4) || '-' || substr(plain, 5, 4) || '-' || substr(plain, 9, 4);
END;
$$;

COMMENT ON FUNCTION access_key.issue_join_code(text, timestamp with time zone) IS '發一組新的加入碼給一個人（owner 是他的 AD，expires 是到期時間，空的是不會過期）：舊的、還沒用過的一起失效；回傳加入碼本身，只有這一次拿得到。';

GRANT EXECUTE ON FUNCTION access_key.issue_join_code(text, timestamp with time zone) TO kunigo;
