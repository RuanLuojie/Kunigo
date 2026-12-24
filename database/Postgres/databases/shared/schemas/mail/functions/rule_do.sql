-- 執行規則：對一封信做一條規則的動作，真的會改到這封信的才寫一列
CREATE OR REPLACE FUNCTION mail.rule_do(letter uuid, owner_id integer, rule_id uuid, acts jsonb) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    act record;
    held boolean;
BEGIN
    FOR act IN
        SELECT d.code, d.type, d.box, d.outcome
          FROM (VALUES (1, 'move', 'move', acts ->> 'move', NULL::text),
                       (2, 'read', 'read', NULL, NULL),
                       (3, 'flag', 'flag', NULL, NULL),
                       (4, 'tag', 'tag', NULL, acts ->> 'tag'),
                       (5, 'delete', 'move', 'deleted', NULL)) AS d(position, code, type, box, outcome)
         WHERE COALESCE(acts ? d.code, false)
         ORDER BY d.position
    LOOP
        held := CASE act.type
                    WHEN 'move' THEN mail.letter_box(letter, 'received') = act.box
                    WHEN 'read' THEN COALESCE((SELECT r.type = 'read' FROM mail.last_reads() AS r WHERE r.mail_id = letter), false)
                    WHEN 'flag' THEN COALESCE((SELECT g.type::text FROM mail.mail AS g WHERE g.mail_id = letter AND g.type IN ('flag', 'unflag') ORDER BY g.created_at DESC, g.id DESC LIMIT 1) = 'flag', false)
                    WHEN 'tag' THEN COALESCE((SELECT g.type::text FROM mail.mail AS g WHERE g.mail_id = letter AND g.type IN ('tag', 'untag') AND g.outcome = act.outcome ORDER BY g.created_at DESC, g.id DESC LIMIT 1) = 'tag', false)
                END;

        CONTINUE WHEN held;

        INSERT INTO mail.mail (type, mail_id, box, outcome, headers, account_id, created_at, updated_at)
        VALUES (act.type, letter, act.box, act.outcome, jsonb_build_object('rule', rule_id), owner_id, clock_timestamp(), clock_timestamp());
    END LOOP;
END;
$$;

COMMENT ON FUNCTION mail.rule_do(uuid, integer, uuid, jsonb) IS '對一封信做一條規則的動作（acts 是規則的 headers 裡的 then）：真的會改到這封信的才寫一列 move、read、flag 或 tag（已經在那個信件匣、已經看過、已經有旗標、已經有這一種分類的不寫），headers 記是哪一條規則做的；收信時比規則、套用到現在符合的信都用它。';
