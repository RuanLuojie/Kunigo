-- 拆條件：把規則的條件拆成欄位、比法、值，寫錯的說出第幾個字、哪裡不對
CREATE OR REPLACE FUNCTION detection_rule.parse(condition text) RETURNS jsonb
    LANGUAGE plpgsql STABLE
    AS $$
DECLARE
    names text[] := ARRAY(SELECT f.field FROM detection_rule.fields() AS f);
    awaits text := 'field';
    field text;
    compare text;
    value jsonb;
    ops text[] := '{(}';
    yes jsonb[] := '{}';
    no jsonb[] := '{}';
    n integer;
    crossed jsonb;
    joined jsonb;
    fault text;
    token record;
BEGIN
    FOR token IN
        SELECT p.text, p.word, 1 + COALESCE(sum(char_length(p.text)) OVER (ORDER BY p.seat ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS seat
          FROM (SELECT m[1] AS text, lower(m[1]) AS word, r.seat
                  FROM regexp_matches(condition, '(\s+|"(?:[^"\\]|\\.)*"|-?[0-9]+(?:\.[0-9]+)?|[A-Za-z_][A-Za-z0-9_]*|!=|.)', 'g') WITH ORDINALITY AS r(m, seat)
                 UNION ALL
                SELECT '', 'end', 2147483647) AS p
         ORDER BY p.seat
    LOOP
        CONTINUE WHEN token.text ~ '^\s+$';
        fault := NULL;
        IF awaits = 'field' THEN
            IF token.word IN ('(', 'not') THEN
                ops := ops || token.word;
            ELSIF token.word = ANY (names) THEN
                field := token.word;
                awaits := 'compare';
            ELSE
                fault := CASE WHEN token.text = '' THEN '條件還沒寫完' WHEN token.text ~ '^[A-Za-z_]' THEN '「' || token.text || '」不是可用欄位' ELSE '要先寫欄位，不是「' || token.text || '」' END;
            END IF;
        ELSIF awaits = 'compare' THEN
            compare := token.word;
            awaits := 'value';
            fault := CASE WHEN token.text = '' THEN '條件還沒寫完' WHEN token.word NOT IN ('=', '!=', '>', '<', 'contains') THEN '「' || field || '」後面要寫 =、!=、>、< 或 contains，不是「' || token.text || '」' END;
        ELSIF awaits = 'value' THEN
            value := CASE WHEN token.text ~ '^".+"$' OR token.text = '""' THEN to_jsonb(regexp_replace(substr(token.text, 2, char_length(token.text) - 2), '\\(.)', '\1', 'g'))
                          WHEN token.text ~ '^-?[0-9]' THEN to_jsonb((token.text)::numeric)
                          WHEN token.word IN ('true', 'false') THEN to_jsonb((token.word)::boolean) END;
            fault := CASE WHEN token.text = '' THEN '條件還沒寫完'
                          WHEN token.text = '"' THEN '雙引號沒有成對'
                          WHEN value IS NULL THEN '值要用雙引號括起來，不是「' || token.text || '」'
                          WHEN compare = 'contains' AND value #>> '{}' = '' THEN 'contains 後面的值不能是空的'
                          WHEN compare IN ('>', '<') AND jsonb_typeof(value) <> 'number' THEN '「' || compare || '」後面要是數字' END;
            yes := yes || jsonb_build_array(jsonb_build_array(jsonb_build_object('field', field, 'compare', replace(compare, '!', ''), 'value', value, 'not', compare = '!=')));
            no := no || jsonb_build_array(jsonb_build_array(jsonb_build_object('field', field, 'compare', replace(compare, '!', ''), 'value', value, 'not', compare <> '!=')));
            awaits := 'join';
        ELSIF token.word IN ('and', 'or', ')', 'end') THEN
            WHILE ops[cardinality(ops)] IN ('and', 'or') AND (token.word <> 'and' OR ops[cardinality(ops)] = 'and') LOOP
                n := cardinality(yes);
                SELECT jsonb_agg(a.one || b.one) INTO crossed
                  FROM jsonb_array_elements(CASE ops[cardinality(ops)] WHEN 'and' THEN yes[n - 1] ELSE no[n - 1] END) AS a(one)
                 CROSS JOIN jsonb_array_elements(CASE ops[cardinality(ops)] WHEN 'and' THEN yes[n] ELSE no[n] END) AS b(one)
                HAVING count(*) <= 200;
                joined := CASE ops[cardinality(ops)] WHEN 'and' THEN no[n - 1] || no[n] ELSE yes[n - 1] || yes[n] END;
                yes := yes[1:n - 2] || CASE ops[cardinality(ops)] WHEN 'and' THEN crossed ELSE joined END;
                no := no[1:n - 2] || CASE ops[cardinality(ops)] WHEN 'and' THEN joined ELSE crossed END;
                ops := ops[1:cardinality(ops) - 1];
            END LOOP;
            IF token.word IN ('and', 'or') THEN
                ops := ops || token.word;
                awaits := 'field';
            ELSE
                fault := CASE WHEN token.word = ')' AND cardinality(ops) = 1 THEN '多了一個右括號' WHEN token.word = 'end' AND cardinality(ops) > 1 THEN '少了一個右括號' END;
                ops := ops[1:cardinality(ops) - 1];
            END IF;
        ELSE
            fault := '要寫 and 或 or，不是「' || token.text || '」';
        END IF;
        PERFORM public.refuse(CASE WHEN btrim(COALESCE(condition, '')) = '' THEN '條件還沒寫' WHEN fault IS NOT NULL THEN '條件第 ' || token.seat || ' 個字：' || fault END);
        WHILE awaits = 'join' AND ops[cardinality(ops)] = 'not' LOOP
            n := cardinality(yes);
            crossed := yes[n];
            yes[n] := no[n];
            no[n] := crossed;
            ops := ops[1:cardinality(ops) - 1];
        END LOOP;
    END LOOP;
    PERFORM public.refuse(CASE WHEN yes[1] IS NULL THEN '條件太長，拆成幾條規則' END);
    RETURN yes[1];
END;
$$;

COMMENT ON FUNCTION detection_rule.parse(text) IS '把條件拆成幾組比對：外層一組一項，任何一組裡的每一個都成立就中；一個比對是 field 欄位、compare 比法（=、>、<、contains）、value 值、not 要不成立才算。條件只收 event_log 的欄位名、=、!=、>、<、contains、用雙引號括起來的字、數字、true、false、and、or、not 和括號，其他的存不進去，寫出第幾個字、哪裡不對。';

GRANT EXECUTE ON FUNCTION detection_rule.parse(text) TO kunigo;
