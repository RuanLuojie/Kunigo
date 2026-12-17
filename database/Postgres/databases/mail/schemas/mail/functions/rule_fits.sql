-- 一封收到的信符不符合一條規則的條件：填了的條件全部符合才算，沒填的不比；一個條件都沒填的不算符合
--   比對不分大小寫：寄件者比寄件者那一整段（名字和信箱），收件者或副本比每一個收件者和副本，主旨比主旨，內文比內文；
--   不包含這些字是主旨和內文都沒有那一段字；有附件是這封信至少有一個附件
--   terms 是規則的條件：{"sender", "recipient", "subject", "body", "without", "attachment"}，字的條件是那一段字，有附件是 true
CREATE FUNCTION mail.rule_fits(letter uuid, terms jsonb) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
SELECT COALESCE((
    SELECT (w.sender <> '' OR w.recipient <> '' OR w.subject <> '' OR w.body <> '' OR w.without <> '' OR w.attachment)
       AND (w.sender = '' OR strpos(lower(COALESCE(m.sender, '')), w.sender) > 0)
       AND (w.recipient = '' OR strpos(lower(array_to_string(COALESCE(m.recipients, '{}') || COALESCE(m.cc, '{}'), ' ')), w.recipient) > 0)
       AND (w.subject = '' OR strpos(lower(COALESCE(m.subject, '')), w.subject) > 0)
       AND (w.body = '' OR strpos(lower(COALESCE(m.text, '')), w.body) > 0)
       AND (w.without = '' OR (strpos(lower(COALESCE(m.subject, '')), w.without) = 0 AND strpos(lower(COALESCE(m.text, '')), w.without) = 0))
       AND (NOT w.attachment OR EXISTS (SELECT 1 FROM mail.mail AS f WHERE f.type = 'file' AND f.mail_id = m.id))
      FROM mail.mail AS m
     CROSS JOIN LATERAL (
            SELECT lower(btrim(COALESCE(terms ->> 'sender', ''))) AS sender,
                   lower(btrim(COALESCE(terms ->> 'recipient', ''))) AS recipient,
                   lower(btrim(COALESCE(terms ->> 'subject', ''))) AS subject,
                   lower(btrim(COALESCE(terms ->> 'body', ''))) AS body,
                   lower(btrim(COALESCE(terms ->> 'without', ''))) AS without,
                   COALESCE(terms -> 'attachment' = 'true'::jsonb, false) AS attachment) AS w
     WHERE m.id = letter AND m.type = 'received'), false);
$$;

COMMENT ON FUNCTION mail.rule_fits(uuid, jsonb) IS '一封收到的信符不符合規則的條件（terms 是規則的 headers 裡的 when）：填了的全部符合才算，比對不分大小寫；一個條件都沒填的不算符合。收信時比規則、算現在符合幾封、套用到現在符合的信都用它。';
