-- 比條件：拿一件事的每一欄，比出它符合哪幾條規則
CREATE OR REPLACE FUNCTION detection_rule.hits(rules jsonb, facts jsonb) RETURNS SETOF integer
    LANGUAGE sql STABLE
    AS $$
    WITH term AS MATERIALIZED (
        SELECT row_number() OVER () AS no, (r.key)::integer AS rule_id, g.seat, t.one ->> 'field' AS field, t.one ->> 'compare' AS compare,
               lower(t.one ->> 'value') AS value, lower(convert_from(convert_to(lower(t.one ->> 'value'), 'UTF8'), 'LATIN1')) AS bytes, jsonb_typeof(t.one -> 'value') = 'number' AS is_number, (t.one ->> 'not')::boolean AS is_not
          FROM jsonb_each(rules) AS r
         CROSS JOIN LATERAL jsonb_array_elements(r.value) WITH ORDINALITY AS g(terms, seat)
         CROSS JOIN LATERAL jsonb_array_elements(g.terms) AS t(one)
    ), fact AS MATERIALIZED (
        SELECT k.field, lower(v.text) AS text, lower(d.text) AS decoded
          FROM (SELECT t.field, bool_or(t.compare = 'contains') AS decodes, facts -> t.field AS value FROM term AS t GROUP BY t.field) AS k
         CROSS JOIN LATERAL (SELECT k.value #>> '{}' AS text WHERE jsonb_typeof(k.value) IN ('string', 'number', 'boolean')
                             UNION ALL
                             SELECT o.name FROM jsonb_object_keys(CASE WHEN jsonb_typeof(k.value) = 'object' THEN k.value ELSE '{}' END) AS o(name)
                             UNION ALL
                             SELECT l.leaf #>> '{}' FROM jsonb_path_query(CASE WHEN jsonb_typeof(k.value) IN ('object', 'array') THEN k.value ELSE '[]' END, 'strict $.**') AS l(leaf)
                              WHERE jsonb_typeof(l.leaf) IN ('string', 'number', 'boolean')) AS v
          LEFT JOIN LATERAL (SELECT convert_from(string_agg(CASE WHEN p.m[1] = '%00' THEN ''::bytea
                                                                 WHEN p.m[1] ~ '^%[0-9A-Fa-f]{2}$' THEN decode(substr(p.m[1], 2), 'hex')
                                                                 ELSE convert_to(replace(p.m[1], '+', ' '), 'UTF8') END, ''::bytea ORDER BY p.seat), 'LATIN1') AS text
                               FROM regexp_matches(v.text, '%[0-9A-Fa-f]{2}|[^%]+|%', 'g') WITH ORDINALITY AS p(m, seat)
                              WHERE k.decodes AND v.text ~ '[%+]') AS d ON true
    ), truth AS (
        SELECT t.rule_id, t.seat,
               COALESCE(bool_or(CASE WHEN t.compare = 'contains' THEN position(t.value IN f.text) > 0 OR COALESCE(position(t.bytes IN f.decoded) > 0, false)
                                     WHEN t.is_number AND pg_input_is_valid(f.text, 'numeric') THEN CASE t.compare WHEN '=' THEN (f.text)::numeric = (t.value)::numeric WHEN '>' THEN (f.text)::numeric > (t.value)::numeric ELSE (f.text)::numeric < (t.value)::numeric END
                                     WHEN t.compare = '=' THEN f.text = t.value END) <> t.is_not, false) AS holds
          FROM term AS t
          LEFT JOIN fact AS f ON f.field = t.field
         GROUP BY t.no, t.rule_id, t.seat, t.is_not
    )
    SELECT DISTINCT s.rule_id FROM (SELECT t.rule_id FROM truth AS t GROUP BY t.rule_id, t.seat HAVING bool_and(t.holds)) AS s;
$$;

COMMENT ON FUNCTION detection_rule.hits(jsonb, jsonb) IS '符合條件的每一條規則：rules 是規則編號對到 detection_rule.parse 拆好的條件，facts 是一件事的每一欄。不分大小寫；contains 原樣或解開網址編碼一次之後有那段字就算（跟 Cloudflare 的 url_decode() 一樣只解一層）；有很多項的欄位，每一項的名稱和內容都比，有一項對就算；沒有內容的欄位，那一個比對不成立。值和送來的內容都只當字、數字來比。';

GRANT EXECUTE ON FUNCTION detection_rule.hits(jsonb, jsonb) TO kunigo;
