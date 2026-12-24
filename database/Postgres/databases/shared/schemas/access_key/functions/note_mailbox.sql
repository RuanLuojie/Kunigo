-- 記下換了本人信箱：留住換之前的信箱，讓「不是我」換得回去
CREATE OR REPLACE FUNCTION access_key.note_mailbox(who text, before text) RETURNS text
    LANGUAGE sql
    AS $$
    INSERT INTO access_key.access_key (type, owner_no, email, target_code)
    VALUES ('mailbox', who, before, (SELECT v.code FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'signed' LIMIT 1))
    RETURNING revoke_token;
$$;

COMMENT ON FUNCTION access_key.note_mailbox(text, text) IS '人員 who（AD）的本人信箱從 before 換掉時記一列，是哪一張票換的照連線設定認；回傳信上「不是我」連結的權杖。';
