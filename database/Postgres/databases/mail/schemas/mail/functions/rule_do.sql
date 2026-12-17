-- 對一封信做一條規則的動作，真的會改到這封信的才寫一列，headers 記是哪一條規則做的（{"rule": 規則的編號}；搬回收件匣時有它的不再比規則）：
--   移到資料夾寫 move（已經在那裡的不寫）、標成已讀取寫 read（已經看過的不寫）、加旗標寫 flag（已經有旗標的不寫）、加分類寫 tag（已經有這一種的不寫）、
--   刪除寫一列搬到刪除的郵件的 move（已經在刪除的郵件的不寫）；照這個順序做，每一件照做完前一件之後的樣子判斷，移到資料夾和刪除都勾的，信在刪除的郵件
--   有沒有看過、在哪一個信件匣照 letter_state、letter_box，旗標、分類照最後一筆，和 vw_mail 的算法一樣
--   每一列的時刻用 clock_timestamp()，後做的排在後面；照呼叫的人的權限跑，Row-Level Security 一樣擋
--   acts 是規則的動作：{"move": 信件匣的代號, "read": true, "flag": true, "tag": 分類的代號, "delete": true}，沒勾的沒有那個鍵
CREATE FUNCTION mail.rule_do(letter uuid, owner_id integer, rule_id uuid, acts jsonb) RETURNS void LANGUAGE plpgsql AS $$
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
        -- 這封信現在已經是這個樣子了嗎
        held := CASE act.type
                    WHEN 'move' THEN mail.letter_box(letter, 'received') = act.box
                    WHEN 'read' THEN mail.letter_state(letter) = 'read'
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
