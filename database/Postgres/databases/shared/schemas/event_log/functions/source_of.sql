-- 是哪一個對象：一件事照規則「封鎖對象」的那一種，是哪一個 IP、網段、帳號、信箱
CREATE OR REPLACE FUNCTION event_log.source_of(facts jsonb, kind text, ipv4_prefix integer, ipv6_prefix integer) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT left(CASE kind
                    WHEN 'ip' THEN host((facts ->> 'ip_address')::inet)
                    WHEN 'network' THEN (network(set_masklen((facts ->> 'ip_address')::inet, CASE family((facts ->> 'ip_address')::inet) WHEN 6 THEN ipv6_prefix ELSE ipv4_prefix END)))::text
                    WHEN 'account' THEN facts ->> 'employee_no'
                    WHEN 'target' THEN lower(facts ->> address.field)
                    WHEN 'email_domain' THEN NULLIF(split_part(lower(facts ->> address.field), '@', 2), '')
                    WHEN 'country' THEN facts ->> 'country'
                    WHEN 'user_agent' THEN facts ->> 'user_agent'
                    WHEN 'path' THEN facts ->> 'path'
                    WHEN 'asn' THEN facts ->> 'asn' END, 500)
      FROM (SELECT CASE WHEN facts ->> 'type' = 'mail_in' THEN 'sender' ELSE 'target' END AS field) AS address;
$$;

COMMENT ON FUNCTION event_log.source_of(jsonb, text, integer, integer) IS '一件事（facts 是欄名對到值）照 kind（detection_rule.group_by 的那幾種）是哪一個對象，寫法跟黑名單的 value 一樣；收到的信（mail_in）的信箱、信箱網域是寄件人的；網段照兩個前綴切，沒有前綴的那一種位址、沒有那一欄的是空的。';

GRANT EXECUTE ON FUNCTION event_log.source_of(jsonb, text, integer, integer) TO kunigo;
