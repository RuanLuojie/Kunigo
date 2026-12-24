-- 「不是我」連結的權杖：讓規則寄出的安全信都帶得到
CREATE OR REPLACE FUNCTION access_key.notice_of(ticket text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT (l.revoke_token)::text FROM access_key.access_key AS l WHERE (l.type)::text = 'login' AND (l.code)::text = notice_of.ticket;
$$;

COMMENT ON FUNCTION access_key.notice_of(text) IS '一次登入（票的編號）的「不是我」連結的權杖；沒有這次登入是空的。';
