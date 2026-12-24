-- 擋哪一種：一件事中了規則，照規則的「封鎖對象」寫進黑名單的是哪一種；收到的信擋的是寄件人，不是收信的人員
CREATE OR REPLACE FUNCTION event_log.block_type(event_type text, kind text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT CASE WHEN event_type <> 'mail_in' THEN kind
                WHEN kind = 'target' THEN 'sender'
                WHEN kind = 'email_domain' THEN 'sender_domain'
                WHEN kind <> 'account' THEN kind END;
$$;

COMMENT ON FUNCTION event_log.block_type(text, text) IS '一件事（event_type 是 event_log.type）照 kind（detection_rule.group_by 的那幾種）寫進黑名單的種類（block_list.type）：收到的信（mail_in）選信箱、信箱網域的是寄件人的（sender、sender_domain），選帳號的是空的、不擋，因為那是收信的人員；其他的事就是 kind。';

GRANT EXECUTE ON FUNCTION event_log.block_type(text, text) TO kunigo;
