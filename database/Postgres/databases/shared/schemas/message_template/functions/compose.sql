-- 組一封信：把範本的內容和樣子寫成收信的人看到的那一封；寄信、信件頁、範本頁的預覽都用這一支
CREATE OR REPLACE FUNCTION message_template.compose(frame text, heading text, preview text, blocks jsonb, common jsonb, welcome jsonb, fields jsonb, mark boolean) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    WITH base AS (
        SELECT '''IBM Plex Sans'',''Noto Sans TC'',-apple-system,BlinkMacSystemFont,''Segoe UI'',''Microsoft JhengHei'',Arial,sans-serif' AS font,
               '''IBM Plex Mono'',Consolas,Menlo,monospace' AS mono,
               CASE frame WHEN 'welcome' THEN welcome ->> 'panel' ELSE common ->> 'paper' END AS paper,
               CASE frame WHEN 'welcome' THEN welcome ->> 'text' ELSE common ->> 'text' END AS ink,
               CASE frame WHEN 'welcome' THEN welcome ->> 'button' ELSE common ->> 'button' END AS button,
               CASE frame WHEN 'welcome' THEN welcome ->> 'background' ELSE common ->> 'background' END AS ground,
               common ->> 'header' AS header,
               (common ->> 'size')::numeric AS size,
               '<div style="display:none;max-height:0;overflow:hidden;">' || replace(message_template.html(preview), '&#123;&#123;&#123;', '{{{') || '</div>' AS peek,
               '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0"' AS sheet
    ), look AS (
        SELECT b.*,
               public.ink_on(b.header, '#f5f0db', '#1b1b1a') AS header_ink,
               public.readable(public.mix(b.ink, b.ground, 0.35), b.ground) AS foot,
               public.mix(b.ink, b.paper, 0.88) AS line,
               public.mix(b.paper, b.ink, 0.25) AS rim,
               public.readable(public.mix(b.ink, b.paper, 0.35), b.paper) AS muted
          FROM base AS b
    ), shape AS (
        SELECT l.*,
               jsonb_build_object('mark', mark, 'fields', fields, 'font', l.font, 'text', l.ink, 'muted', l.muted, 'button', l.button, 'button_ink', public.ink_on(l.button, '#f5f0db', '#1b1b1a'))
               || CASE frame WHEN 'welcome'
                       THEN jsonb_build_object('link', l.ink, 'line', l.rim, 'edge', l.rim, 'size', 13.75, 'size_line', 22, 'small', 11, 'small_line', 17.6, 'title', 21.48, 'title_line', 28,
                                               'pad', 21, 'far', 13, 'near', 8, 'radius', 0, 'stacked', true, 'bleed', true)
                       ELSE jsonb_build_object('link', common ->> 'link', 'line', l.line, 'edge', l.ink, 'size', l.size, 'size_line', round(l.size * 1.6), 'small', 13, 'small_line', 20, 'title', l.size + 4, 'title_line', round((l.size + 4) * 1.4),
                                               'pad', 34, 'far', 21, 'near', 13, 'radius', common ->> 'radius', 'stacked', false, 'bleed', false) END AS tokens
          FROM look AS l
    ), body AS (
        SELECT string_agg('<tr' || CASE WHEN (s.tokens ->> 'mark')::boolean THEN ' data-block="' || (e.seat - 1) || '"' ELSE '' END || '><td align="' || e.align || '" style="padding:'
                     || CASE WHEN e.above IS NULL THEN s.tokens ->> 'pad'
                             WHEN e.above IN ('table', 'image', 'line') OR e.type IN ('table', 'image', 'line') THEN s.tokens ->> 'far'
                             ELSE s.tokens ->> 'near' END || 'px '
                     || CASE WHEN e.type = 'line' AND (s.tokens ->> 'bleed')::boolean THEN '0' ELSE s.tokens ->> 'pad' END || 'px '
                     || CASE WHEN e.is_last THEN s.tokens ->> 'pad' ELSE '0' END || 'px;font-family:' || (s.tokens ->> 'font') || ';">'
                     || CASE e.type
                            WHEN 'title' THEN '<div data-runs="runs" style="font-size:' || (s.tokens ->> 'title') || 'px;line-height:' || (s.tokens ->> 'title_line') || 'px;font-weight:800;color:' || (s.tokens ->> 'text') || ';text-align:' || e.align || ';">' || message_template.compose_runs(e.one -> 'runs', s.tokens) || '</div>'
                            WHEN 'text' THEN '<div data-runs="runs" style="'
                                 || CASE WHEN e.one ->> 'size' = 'small'
                                         THEN 'font-size:' || (s.tokens ->> 'small') || 'px;line-height:' || (s.tokens ->> 'small_line') || 'px;color:' || (s.tokens ->> 'muted')
                                         ELSE 'font-size:' || (s.tokens ->> 'size') || 'px;line-height:' || (s.tokens ->> 'size_line') || 'px;color:' || (s.tokens ->> 'text') END
                                 || ';text-align:' || e.align || ';">' || message_template.compose_runs(e.one -> 'runs', CASE WHEN e.one ->> 'size' = 'small' THEN s.tokens || jsonb_build_object('link', s.tokens ->> 'muted') ELSE s.tokens END) || '</div>'
                            WHEN 'button' THEN '<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td bgcolor="' || (s.tokens ->> 'button') || '" style="background-color:' || (s.tokens ->> 'button') || ';border-radius:' || (s.tokens ->> 'radius') || 'px;"><a data-label="text" href="' || COALESCE(message_template.href(e.one), '')
                                 || '" style="display:inline-block;padding:9px 21px;font-size:14px;line-height:22px;font-weight:800;color:' || (s.tokens ->> 'button_ink') || ';text-decoration:none;font-family:' || (s.tokens ->> 'font') || ';">' || message_template.html(e.one ->> 'text') || '</a></td></tr></table>'
                            WHEN 'table' THEN (
                                 SELECT '<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" style="border-top:1px solid ' || (s.tokens ->> 'edge') || ';">'
                                        || string_agg('<tr>'
                                             || CASE WHEN (s.tokens ->> 'stacked')::boolean
                                                     THEN '<td style="padding:8px 0;border-bottom:1px solid ' || r.line || ';"><div data-label="rows.' || (r.seat - 1) || '.name" style="font-size:' || (s.tokens ->> 'small') || 'px;line-height:' || (s.tokens ->> 'small_line') || 'px;color:' || (s.tokens ->> 'muted') || ';">' || message_template.html(r.item ->> 'name')
                                                          || '</div><div data-runs="rows.' || (r.seat - 1) || '.runs" style="font-size:' || (s.tokens ->> 'size') || 'px;line-height:' || (s.tokens ->> 'size_line') || 'px;color:' || (s.tokens ->> 'text') || ';word-break:break-word;">'
                                                     ELSE '<td width="96" valign="top" data-label="rows.' || (r.seat - 1) || '.name" style="width:96px;padding:9px 8px 9px 0;border-bottom:1px solid ' || r.line || ';font-size:13px;line-height:20px;color:' || (s.tokens ->> 'muted') || ';">' || message_template.html(r.item ->> 'name')
                                                          || '</td><td valign="top" style="padding:9px 0;border-bottom:1px solid ' || r.line || ';font-size:13px;line-height:20px;color:' || (s.tokens ->> 'text') || ';word-break:break-word;"><div data-runs="rows.' || (r.seat - 1) || '.runs">' END
                                             || message_template.compose_runs(r.item -> 'runs', s.tokens || '{"in_table": true}') || '</div></td></tr>', '' ORDER BY r.seat) || '</table>'
                                   FROM (SELECT x.item, x.seat, CASE WHEN x.seat = count(*) OVER () THEN s.tokens ->> 'edge' ELSE s.tokens ->> 'line' END AS line
                                           FROM jsonb_array_elements(e.one -> 'rows') WITH ORDINALITY AS x(item, seat)) AS r)
                            WHEN 'image' THEN COALESCE('<a href="' || message_template.href(e.one) || '">', '')
                                 || '<img src="cid:' || (e.one ->> 'code') || '" width="' || (e.one ->> 'width') || '" alt="' || message_template.html(COALESCE(e.one ->> 'alt', '')) || '" border="0" style="display:block;width:100%;max-width:' || (e.one ->> 'width') || 'px;height:auto;border:0;">'
                                 || CASE WHEN message_template.href(e.one) IS NOT NULL THEN '</a>' ELSE '' END
                            WHEN 'line' THEN '<div style="border-top:1px solid ' || (s.tokens ->> 'line') || ';font-size:0;line-height:0;">&nbsp;</div>'
                        END || '</td></tr>', '' ORDER BY e.seat) AS html
          FROM shape AS s
         CROSS JOIN (SELECT x.one, x.seat, x.one ->> 'type' AS type, COALESCE(x.one ->> 'align', 'left') AS align,
                            lag(x.one ->> 'type') OVER (ORDER BY x.seat) AS above, x.seat = count(*) OVER () AS is_last
                       FROM jsonb_array_elements(blocks) WITH ORDINALITY AS x(one, seat)) AS e
    ), logo AS (
        SELECT i.code, w.width, round(w.width * i.height / i.width) AS height,
               CASE WHEN public.contrast(i.tone, common ->> 'header') < 2 THEN 'background-color:' || public.ink_on(common ->> 'header') || ';' ELSE '' END AS plate
          FROM message_template.message_template AS i
         CROSS JOIN LATERAL (SELECT least(160, round(40.0 * i.width / i.height)) AS width) AS w
         WHERE i.type = 'image' AND i.code = COALESCE(common ->> 'logo', 'logo')
    )
    SELECT replace('<!DOCTYPE html><html lang="zh-Hant"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="X-UA-Compatible" content="IE=edge"><title>' || message_template.html(heading) || '</title>'
           || CASE frame WHEN 'welcome'
              THEN CASE WHEN public.ink_on(s.ground) <> '#1b1b1a' AND public.ink_on(s.paper) <> '#1b1b1a'
                        THEN '<meta name="color-scheme" content="dark"><meta name="supported-color-schemes" content="dark"><style>u + .body .gm-screen{background:#000;mix-blend-mode:screen;}u + .body .gm-diff{background:#000;mix-blend-mode:difference;}</style>' ELSE '' END
                   || '<style>@media (max-width:860px){.left,.right{display:block!important;width:100%!important;}.mid{display:none!important;}.right{padding-top:21px!important;}.left img{width:100%!important;height:auto!important;}}</style></head>'
                   || '<body class="body" bgcolor="' || s.ground || '" style="margin:0;padding:0;background-color:' || s.ground || ';background-image:linear-gradient(' || s.ground || ',' || s.ground || ');">' || s.peek
                   || s.sheet || ' bgcolor="' || s.ground || '" style="background-color:' || s.ground || ';background-image:linear-gradient(' || s.ground || ',' || s.ground || ');"><tr><td align="center" style="padding:34px 21px;">'
                   || s.sheet || ' style="max-width:1080px;"><tr><td style="padding:0 0 21px;"><div class="gm-screen"><div class="gm-diff" style="font-family:' || s.font || ';font-size:13.75px;line-height:22px;color:' || public.readable(s.ink, s.ground) || ';font-weight:800;">{{{company}}}</div></div></td></tr><tr><td>'
                   || s.sheet || '><tr><td class="left" width="360" valign="top" style="width:360px;"><img src="cid:' || COALESCE(welcome ->> 'picture', 'machine-room') || '" width="360" alt="" border="0" style="display:block;width:360px;height:auto;border:0;"></td><td class="mid" style="min-width:34px;font-size:0;line-height:0;">&nbsp;</td>'
                   || '<td class="right" width="460" valign="middle" style="width:460px;"><div style="background-color:' || s.paper || ';background-image:linear-gradient(' || s.paper || ',' || s.paper || ');"><div class="gm-screen"><div class="gm-diff">'
                   || s.sheet || ' bgcolor="' || s.paper || '" style="background-color:' || s.paper || ';border:1px solid ' || s.rim || ';"><tr><td style="padding:8px 21px;border-bottom:1px solid ' || s.rim || ';">'
                   || s.sheet || '><tr><td data-heading style="font-family:' || s.mono || ';font-size:11px;line-height:17.6px;color:' || s.muted || ';">' || message_template.html(heading) || '</td><td align="right" style="font-family:' || s.mono || ';font-size:11px;line-height:17.6px;color:' || s.muted || ';">{{{sent_at}}}</td></tr></table></td></tr>'
                   || COALESCE(b.html, '') || '</table></div></div></div></td></tr></table></td></tr></table></td></tr></table></body></html>'
              ELSE '</head><body bgcolor="' || s.ground || '" style="margin:0;padding:0;background-color:' || s.ground || ';">' || s.peek
                   || s.sheet || ' bgcolor="' || s.header || '" style="background-color:' || s.header || ';"><tr><td align="center" style="padding:21px 21px;">'
                   || s.sheet || ' style="max-width:600px;"><tr><td width="' || g.width || '" valign="middle" style="width:' || g.width || 'px;padding:0 13px 0 0;"><img src="cid:' || g.code || '" width="' || g.width || '" height="' || g.height || '" alt="" border="0" style="display:block;width:' || g.width || 'px;height:' || g.height || 'px;border:0;' || g.plate || '"></td>'
                   || '<td valign="middle" style="font-family:' || s.font || ';"><div style="font-size:13.75px;line-height:20px;color:' || s.header_ink || ';font-weight:800;">{{{company}}}</div><div data-heading style="font-size:17px;line-height:24px;color:' || s.header_ink || ';font-weight:800;">' || message_template.html(heading) || '</div></td></tr></table></td></tr></table>'
                   || s.sheet || ' bgcolor="' || s.ground || '" style="background-color:' || s.ground || ';"><tr><td align="center" style="padding:34px 13px;">'
                   || s.sheet || ' bgcolor="' || s.paper || '" style="max-width:600px;background-color:' || s.paper || ';border:1px solid ' || s.line || ';">' || COALESCE(b.html, '') || '</table>'
                   || s.sheet || ' style="max-width:600px;"><tr><td data-footer style="padding:21px 0 0;font-family:' || s.font || ';font-size:12px;line-height:19px;color:' || s.foot || ';">' || message_template.compose_runs(common -> 'footer', s.tokens || jsonb_build_object('link', s.foot)) || '</td></tr></table></td></tr></table></body></html>' END,
           '{{{product}}}', message_template.html(common ->> 'product'))
      FROM shape AS s CROSS JOIN body AS b CROSS JOIN logo AS g;
$$;

COMMENT ON FUNCTION message_template.compose(text, text, text, jsonb, jsonb, jsonb, jsonb, boolean) IS '組一封信的 HTML：frame 是用哪一份樣子（common、welcome），值留成 {{{代號}}}（站台稱呼直接換成字）；頂端、按鈕、淡字、線的顏色由選的顏色算；mark 是真的時標出每一塊和每個值給範本頁認，data-runs、data-label 是範本頁改字的地方。';
