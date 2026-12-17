-- 收下一封寄到人員公司信箱的信：寫一列 received 和每個附件一列 file，都算在收信的人名下；同一封信再送來一次什麼都不多寫
--   給從外面把信拿回來的程式呼叫（Kunigo.EdgeJob 從 Cloudflare 拿回來）；照呼叫的人的權限跑，這一筆交易裡把 app.account_id 設成收信的人，Row-Level Security 才寫得進他的列
--   body 是信的純文字版，html 是 html 版（信裡的圖已經換成 data: 網址）；只有 html 版的，純文字版由觸發器照 html 算
--   files 一個附件一個元素：{"filename", "content"（base64）, "content_type"}
CREATE FUNCTION mail.receive(letter_id uuid, owner_id integer, received_at timestamp with time zone, sender text, recipients text[], cc text[], reply_to text[], subject text, body text, html text, files jsonb)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    PERFORM set_config('app.account_id', owner_id::text, true);

    INSERT INTO mail.mail (id, type, sender, recipients, cc, reply_to, subject, text, html, account_id, created_at, updated_at)
    VALUES (letter_id, 'received', left(sender, 255), recipients, cc, reply_to, left(subject, 255), body, html, owner_id, received_at, received_at)
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO mail.mail (id, type, mail_id, subject, size, attachments, account_id, created_at, updated_at)
    SELECT md5(letter_id::text || '/' || f.position::text)::uuid, 'file', letter_id, left(f.one ->> 'filename', 255),
           octet_length(decode(f.one ->> 'content', 'base64')),
           jsonb_build_array(jsonb_build_object('filename', left(f.one ->> 'filename', 255), 'content', f.one ->> 'content', 'content_type', f.one ->> 'content_type')),
           owner_id, received_at, received_at
      FROM jsonb_array_elements(COALESCE(files, '[]'::jsonb)) WITH ORDINALITY AS f(one, position)
    ON CONFLICT (id) DO NOTHING;
END;
$$;

COMMENT ON FUNCTION mail.receive(uuid, integer, timestamp with time zone, text, text[], text[], text[], text, text, text, jsonb) IS '收下一封寄到人員公司信箱的信：寫一列 received（純文字版和 html 版的內文）和每個附件一列 file，算在收信的人名下；letter_id 由呼叫的一方照那封信算出來，同一封信再送來一次什麼都不多寫。';

GRANT EXECUTE ON FUNCTION mail.receive(uuid, integer, timestamp with time zone, text, text[], text[], text[], text, text, text, jsonb) TO kunigo;
