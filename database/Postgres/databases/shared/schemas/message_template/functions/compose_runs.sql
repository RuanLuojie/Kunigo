-- 一段字：把字、粗體、斜體、連結、值寫成信裡的 HTML
CREATE OR REPLACE FUNCTION message_template.compose_runs(runs jsonb, look jsonb) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT COALESCE(string_agg(
               COALESCE('<a href="' || h.href || CASE WHEN (look ->> 'mark')::boolean THEN '" data-to="' || (r.one ->> 'to') || '" data-url="' || message_template.html(COALESCE(r.one ->> 'url', '')) ELSE '' END || '" style="color:' || (look ->> 'link') || ';">', '')
               || CASE WHEN (r.one ->> 'bold')::boolean THEN '<strong style="font-weight:800;">' ELSE '' END
               || CASE WHEN (r.one ->> 'italic')::boolean THEN '<em>' ELSE '' END
               || CASE WHEN r.one ? 'field'
                       THEN CASE WHEN (look ->> 'mark')::boolean THEN '<span data-field="' || (r.one ->> 'field') || '">' ELSE '' END
                            || CASE WHEN f.is_mono THEN '<span style="font-family:''IBM Plex Mono'',Consolas,Menlo,monospace;">' ELSE '' END
                            || CASE WHEN f.is_mail THEN '<a href="mailto:{{{' || (r.one ->> 'field') || '}}}" style="color:inherit;text-decoration:none;">' ELSE '' END
                            || '{{{' || (r.one ->> 'field') || '}}}'
                            || CASE WHEN f.is_mail THEN '</a>' ELSE '' END
                            || CASE WHEN f.is_mono THEN '</span>' ELSE '' END
                            || CASE WHEN (look ->> 'mark')::boolean THEN '</span>' ELSE '' END
                       ELSE replace(message_template.html(r.one ->> 'text'), E'\n', '<br>') END
               || CASE WHEN (r.one ->> 'italic')::boolean THEN '</em>' ELSE '' END
               || CASE WHEN (r.one ->> 'bold')::boolean THEN '</strong>' ELSE '' END
               || CASE WHEN h.href IS NOT NULL THEN '</a>' ELSE '' END, '' ORDER BY r.seat), '')
      FROM jsonb_array_elements(runs) WITH ORDINALITY AS r(one, seat)
     CROSS JOIN LATERAL (SELECT message_template.href(r.one) AS href) AS h
     CROSS JOIN LATERAL (
        SELECT COALESCE(bool_or((d ->> 'mono')::boolean AND (look ->> 'in_table')::boolean), false) AS is_mono,
               COALESCE(bool_or((d ->> 'mail')::boolean AND h.href IS NULL), false) AS is_mail
          FROM jsonb_array_elements(look -> 'fields') AS d WHERE d ->> 'code' = r.one ->> 'field') AS f;
$$;

COMMENT ON FUNCTION message_template.compose_runs(jsonb, jsonb) IS '一串 runs 寫成 HTML，字都轉義；look 是這封信的樣子（compose 算的），mark 是真的時每個值外面包一層 data-field、連結寫上 data-to 和 data-url，給範本頁認。';
