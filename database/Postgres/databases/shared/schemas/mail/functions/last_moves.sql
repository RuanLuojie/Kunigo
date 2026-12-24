-- 每一封搬過的信最後一次搬到哪一個信件匣
CREATE OR REPLACE FUNCTION mail.last_moves() RETURNS TABLE (mail_id uuid, box text)
    LANGUAGE sql STABLE
    AS $$
SELECT DISTINCT ON (v.mail_id) v.mail_id, v.box::text FROM mail.mail AS v WHERE v.type = 'move' ORDER BY v.mail_id, v.created_at DESC, v.id DESC;
$$;

COMMENT ON FUNCTION mail.last_moves() IS '每一封搬過的信最後一次搬到哪一個信件匣（沒搬過的沒有這一列）；信在哪一個信件匣（mail.letter_box、vw_mail）都照它。';
