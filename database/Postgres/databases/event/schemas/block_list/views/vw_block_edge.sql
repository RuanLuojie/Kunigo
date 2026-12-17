-- Cloudflare 要的形狀：items＝IP 清單的全部項目；rule＝擋人規則的條件；wake＝下一筆到期的時刻（沒有就不出這一列）
CREATE VIEW block_list.vw_block_edge WITH (security_invoker = true) AS
 SELECT 'items'::character varying AS type,
    COALESCE(( SELECT jsonb_agg(jsonb_build_object('ip', b.value, 'comment', "left"(b.reason, 500)) ORDER BY b.value) AS jsonb_agg
           FROM block_list.vw_block b
          WHERE ((b.type)::text = ANY ((ARRAY['ip'::character varying, 'network'::character varying])::text[]))), '[]'::jsonb) AS items,
    NULL::text AS expression,
    NULL::timestamp with time zone AS wake_at
UNION ALL
 SELECT 'rule'::character varying AS type,
    NULL::jsonb AS items,
    concat_ws(' or '::text, '(ip.src in $kunigo_block)', ( SELECT (('(ip.geoip.country in {'::text || string_agg((to_json(b.value))::text, ' '::text ORDER BY b.value)) || '})'::text)
           FROM block_list.vw_block b
          WHERE ((b.type)::text = 'country'::text)), ( SELECT (('(http.user_agent in {'::text || string_agg((to_json(b.value))::text, ' '::text ORDER BY b.value)) || '})'::text)
           FROM block_list.vw_block b
          WHERE ((b.type)::text = 'user_agent'::text)), ( SELECT (('(http.request.uri.path in {'::text || string_agg((to_json(b.value))::text, ' '::text ORDER BY b.value)) || '})'::text)
           FROM block_list.vw_block b
          WHERE ((b.type)::text = 'path'::text))) AS expression,
    NULL::timestamp with time zone AS wake_at
UNION ALL
 -- 看請求內容、要擋的偵測規則：合成一條條件，原樣或解開網址編碼一次，轉小寫後包含那段字就擋；沒有規則時是空的（那一條關掉）
 SELECT 'detect'::character varying AS type,
    NULL::jsonb AS items,
    ( SELECT string_agg(concat('(lower(', f.field, ') contains ', f.pattern, ' or lower(url_decode(', f.field, ')) contains ', f.pattern, ')'), ' or ' ORDER BY r.id)
           FROM detection_rule.detection_rule r
            CROSS JOIN LATERAL ( SELECT CASE (r.field)::text WHEN 'path' THEN 'raw.http.request.uri.path' WHEN 'query' THEN 'raw.http.request.uri.query' ELSE 'http.user_agent' END AS field,
                    (to_json(lower((r.pattern)::text)))::text AS pattern) f
          WHERE r.is_active AND (r.type)::text = 'content' AND r.blocks AND (r.event_type)::text = 'request'
            AND (r.field)::text = ANY (ARRAY['path', 'query', 'user_agent'])) AS expression,
    NULL::timestamp with time zone AS wake_at
UNION ALL
 SELECT 'wake'::character varying AS type,
    NULL::jsonb AS items,
    NULL::text AS expression,
    min(b.expires_at) AS wake_at
   FROM block_list.vw_block b
  WHERE (b.expires_at IS NOT NULL)
 HAVING (min(b.expires_at) IS NOT NULL);

COMMENT ON VIEW block_list.vw_block_edge IS '黑名單交給 Cloudflare 的形狀，Kunigo.EdgeJob 讀：items 整份換掉 IP 清單 kunigo_block；rule 換掉每個網域 ref＝kunigo_block 那條規則的條件；detect 換掉每個網域 ref＝kunigo_detect 那條規則的條件（看請求內容的偵測規則，空的就關掉那一條）；wake 是下一筆到期的時刻，到時再同步一次。account、target、email_domain 在請求內容裡，Cloudflare 看不到，只由站台擋。';

COMMENT ON COLUMN block_list.vw_block_edge.type IS 'items、rule、detect、wake。';

COMMENT ON COLUMN block_list.vw_block_edge.items IS '[items] IP 清單的全部項目：還擋著的 ip、network，一項 {ip, comment}。';

COMMENT ON COLUMN block_list.vw_block_edge.expression IS '[rule] 擋人規則的條件：清單裡的位址，加上還擋著的國家、裝置字串、路徑；[detect] 看請求內容的偵測規則合成的條件，沒有規則是空的。';

COMMENT ON COLUMN block_list.vw_block_edge.wake_at IS '[wake] 還擋著的對象中最早到期的時刻。';

GRANT SELECT ON block_list.vw_block_edge TO kunigo;
