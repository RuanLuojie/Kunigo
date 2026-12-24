-- 刪除信：搬到刪除的郵件；說好永久刪除的，草稿連附件刪掉，其他的哪裡都看不到
CREATE OR REPLACE FUNCTION mail.remove_letters(letters uuid[], gone uuid[]) RETURNS void
    LANGUAGE sql
    AS $$
INSERT INTO mail.mail (type, mail_id, box, account_id)
SELECT 'move', x.id, x.box, NULLIF(current_setting('app.account_id', true), '')::int
  FROM (SELECT o.id, 'deleted' AS box FROM unnest(letters) AS o(id)
        UNION ALL
        SELECT o.id, 'gone' FROM unnest(gone) AS o(id) WHERE NOT EXISTS (SELECT 1 FROM mail.vw_mail AS d WHERE d.type = 'draft' AND d.id = o.id)) AS x;
DELETE FROM mail.mail AS d USING mail.vw_mail AS v WHERE d.id = ANY (gone) AND v.type = 'draft' AND v.id = d.id;
$$;

COMMENT ON FUNCTION mail.remove_letters(uuid[], uuid[]) IS '刪除勾的信：letters 搬到刪除的郵件；gone 永久刪除，草稿連附件整份刪掉，其他的搬到 gone（不再出現）。有一封不行就都不做。';
