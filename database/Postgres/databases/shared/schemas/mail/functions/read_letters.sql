-- 看過了：把一封信，或一個信件匣裡每一封還沒看過的信記成看過了，看過的不多記
CREATE OR REPLACE FUNCTION mail.read_letters(letter uuid, place text) RETURNS integer
    LANGUAGE sql
    AS $$
WITH done AS (
    INSERT INTO mail.mail (type, mail_id, account_id)
    SELECT 'read', v.id, NULLIF(current_setting('app.account_id', true), '')::int
      FROM mail.vw_mail AS v
     WHERE v.type = 'unread' AND (v.id = letter OR v.box = place)
    RETURNING 1)
SELECT count(*)::integer FROM done;
$$;

COMMENT ON FUNCTION mail.read_letters(uuid, text) IS '把還沒看過的信記成看過了，回記了幾封：letter 是打開的那一封，place 是「全部標成已讀取」的那一個信件匣，另一個給空的；看過的信不多記。';
