-- 一封還沒寄出的信接下來用哪一個寄件服務：照順序第一個能用、這一輪還沒回過錯的；沒有是空的
CREATE OR REPLACE FUNCTION mail.next_sender(letter uuid) RETURNS integer
    LANGUAGE sql STABLE
    AS $$
SELECT s.id
  FROM sender.vw_sender AS s
 WHERE s.usable
   AND NOT EXISTS (SELECT 1 FROM mail.mail AS r
                    WHERE r.mail_id = letter AND r.type = 'result' AND r.outcome = 'rejected' AND r.sender_id = s.id
                      AND r.created_at >= COALESCE((SELECT max(a.created_at) FROM mail.mail AS a WHERE a.mail_id = letter AND a.type = 'retry'), '-infinity'))
 ORDER BY s.position, s.id
 LIMIT 1;
$$;

COMMENT ON FUNCTION mail.next_sender(uuid) IS '一封還沒寄出的信接下來用哪一個寄件服務（sender.sender 的 id）：照順序第一個能用、從最後一次重寄起還沒回過錯的；每一個都回過錯是空的。';
