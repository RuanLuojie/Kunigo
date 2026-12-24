-- 換回本人信箱：信箱換回去、記一筆，並通知每一位管理員
CREATE OR REPLACE FUNCTION principal.restore_mailbox(who text, address text, ticket text, changed_at timestamp with time zone) RETURNS void
    LANGUAGE plpgsql
    AS $$
DECLARE
    target principal.principal%ROWTYPE;
    actor text;
BEGIN
    SELECT * INTO target FROM principal.principal AS u WHERE (u.type)::text = 'user' AND (u.employee_no)::text = who;
    SELECT (v.name)::text INTO actor FROM access_key.vw_access_key AS v WHERE (v.type)::text = 'ticket' AND (v.code)::text = ticket;

    PERFORM event_log.log_change('user', who, target.name, 'mailbox_back', '[]'::jsonb);
    UPDATE principal.principal AS u SET forward_to = CASE WHEN u.english_name IS NULL THEN NULLIF(address, (u.email)::text) ELSE address END WHERE u.id = target.id;

    PERFORM mail.queue(a.email, 'account_mailbox_back',
                       jsonb_build_object('name', a.name, 'person', target.name, 'account', target.email, 'actor', COALESCE(actor, '—'), 'address', principal.mask_address(address),
                                          'changed_at', to_char(changed_at AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI'),
                                          'time', to_char(now() AT TIME ZONE (SELECT brand.time_zone()), 'YYYY-MM-DD HH24:MI')))
       FROM principal.admins() AS a;
END;
$$;

COMMENT ON FUNCTION principal.restore_mailbox(text, text, text, timestamp with time zone) IS '本人按「不是我」：人員 who（AD）的本人信箱換回 address（沒有英文全名、跟公司信箱一樣時清空），在人員頁記一筆「按「不是我」換回」，寄安全信給每一位管理員，寫是誰（ticket 是他拿著的票）在 changed_at 換的。';
