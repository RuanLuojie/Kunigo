-- 收下一封寄到人員公司信箱的信：寫一列 received 和每個附件一列 file，都算在收信的人名下，記一筆事件紀錄；同一封信再送來一次什麼都不多寫
CREATE OR REPLACE FUNCTION mail.receive(letter_id uuid, owner_id integer, received_at timestamp with time zone, sender text, recipients text[], cc text[], reply_to text[], subject text, body text, html text, files jsonb, headers jsonb)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    held text;
BEGIN
    PERFORM set_config('app.account_id', owner_id::text, true), set_config('app.role', 'receive', true);
    SELECT string_agg(DISTINCT h.reason, '、') INTO held FROM block_list.holds(jsonb_build_object('type', 'mail_in', 'sender', mail.bare(receive.sender))) AS h;

    INSERT INTO mail.mail (id, type, sender, recipients, cc, reply_to, subject, text, html, account_id, created_at, updated_at)
    SELECT letter_id, 'received', left(receive.sender, 255), receive.recipients, receive.cc, receive.reply_to, left(receive.subject, 255), receive.body, receive.html, owner_id, received_at, received_at
     WHERE held IS NULL
    ON CONFLICT (id) DO NOTHING;
    IF NOT FOUND AND (held IS NULL OR EXISTS (SELECT 1 FROM mail.mail AS m WHERE m.id = letter_id)) THEN
        RETURN;
    END IF;

    INSERT INTO mail.mail (id, type, mail_id, subject, size, attachments, account_id, created_at, updated_at)
    SELECT md5(letter_id::text || '/' || f.position::text)::uuid, 'file', letter_id, left(f.one ->> 'filename', 255),
           octet_length(decode(f.one ->> 'content', 'base64')),
           jsonb_build_array(jsonb_build_object('filename', left(f.one ->> 'filename', 255), 'content', f.one ->> 'content', 'content_type', f.one ->> 'content_type')),
           owner_id, received_at, received_at
      FROM jsonb_array_elements(COALESCE(files, '[]'::jsonb)) WITH ORDINALITY AS f(one, position)
     WHERE held IS NULL;

    PERFORM event_log.record(jsonb_build_object(
        'type', 'mail_in',
        'blocked_by', held,
        'employee_no', (SELECT p.employee_no FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND p.id = owner_id),
        'sender', mail.bare(receive.sender),
        'reply_to', array_to_string(receive.reply_to, ', '),
        'subject', receive.subject,
        'links', (SELECT jsonb_agg(DISTINCT replace(l.found[1], '&amp;', '&')) FROM regexp_matches(concat_ws(' ', receive.html, receive.body), 'https?://[^\s"''<>]+', 'gi') AS l(found)),
        'attachments', (SELECT jsonb_agg(jsonb_build_object('name', left(f.one ->> 'filename', 255), 'type', f.one ->> 'content_type', 'size', octet_length(decode(f.one ->> 'content', 'base64')))) FROM jsonb_array_elements(COALESCE(receive.files, '[]'::jsonb)) AS f(one)),
        'headers', receive.headers,
        'sender_check', substring(receive.headers -> 'authentication-results' ->> 0 FROM '(?i)^\s*(mx\.cloudflare\.net\s*;.*)$'),
        'sender_host', substring(receive.headers -> 'received' ->> 0 FROM '(?i)^\s*from\s+(.+?)\s+by\s')));
END;
$$;

COMMENT ON FUNCTION mail.receive(uuid, integer, timestamp with time zone, text, text[], text[], text[], text, text, text, jsonb, jsonb) IS '收下一封寄到人員公司信箱的信：寫一列 received（純文字版和 html 版的內文）和每個附件一列 file，算在收信的人名下；letter_id 由呼叫的一方照那封信算出來，同一封信再送來一次什麼都不多寫。headers 是信上的標頭：小寫的名稱對到它的每一個內容，照信上的順序；寄件人驗證過不過只認第一個 Authentication-Results，而且要是 Cloudflare 寫的，後面的誰都寫得進去。寄件人在黑名單上的不收，信和附件都不寫；收下的、不收的都記一筆 mail_in，不收的寫封鎖原因。';

GRANT EXECUTE ON FUNCTION mail.receive(uuid, integer, timestamp with time zone, text, text[], text[], text[], text, text, text, jsonb, jsonb) TO edgejob;
