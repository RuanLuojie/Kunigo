-- 外洩檢查的結果：每一組記一列查了一次外洩（只新增）；次數比上次多的，照主人排一封外洩提醒
CREATE FUNCTION vault_entry.record_breach(ids integer[], counts integer[]) RETURNS integer LANGUAGE plpgsql AS $$
DECLARE
    mails integer;
BEGIN
    CREATE TEMP TABLE IF NOT EXISTS breach_before (id integer, owner_no text, was integer) ON COMMIT DROP;
    TRUNCATE breach_before;
    INSERT INTO breach_before
    SELECT v.id, v.owner_no, v.breach_count
      FROM vault_entry.vw_vault AS v
      JOIN unnest(ids) AS x(id) ON x.id = v.id
     WHERE v.type = 'item';

    INSERT INTO vault_entry.vault_entry (type, owner_no, item_id, breach_count)
    SELECT 'breach', b.owner_no, b.id, x.count
      FROM breach_before AS b
      JOIN unnest(ids, counts) AS x(id, count) ON x.id = b.id;

    -- 名字先轉義：範本把變數原樣放進 HTML
    WITH rose AS (
        SELECT b.owner_no, count(*) AS n
          FROM breach_before AS b
          JOIN unnest(ids, counts) AS x(id, count) ON x.id = b.id
         WHERE x.count > coalesce(b.was, 0)
         GROUP BY b.owner_no
    ), m AS (
        INSERT INTO mail.mail (sender, recipients, subject, template_id, template_variables)
        SELECT t.sender, ARRAY[u.email::text], t.title, t.code,
               jsonb_build_object('name', replace(replace(replace(u.name, '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), 'count', r.n::text)
          FROM rose AS r
          JOIN principal.principal AS u ON u.employee_no = r.owner_no AND u.type = 'user'
               AND NOT EXISTS (SELECT 1 FROM principal.principal AS e WHERE e.type IN ('suspend', 'delete') AND e.parent_nos @> ARRAY[u.employee_no::text])
          JOIN message_template.message_template AS t ON t.code = 'vault_breach' AND t.channel = 'email' AND t.is_active
        RETURNING id
    )
    SELECT count(*) INTO mails FROM m;
    RETURN mails;
END;
$$;

COMMENT ON FUNCTION vault_entry.record_breach(integer[], integer[]) IS '寫回外洩檢查的次數（每一組一列 breach），次數變多的照主人排外洩提醒；回排了幾封信。';
