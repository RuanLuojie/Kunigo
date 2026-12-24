-- 一封信現在在哪一個信件匣
CREATE OR REPLACE FUNCTION mail.letter_box(letter uuid, kind text) RETURNS text
    LANGUAGE sql STABLE
    AS $$
SELECT mail.box_of((SELECT v.box FROM mail.last_moves() AS v WHERE v.mail_id = letter), kind);
$$;
