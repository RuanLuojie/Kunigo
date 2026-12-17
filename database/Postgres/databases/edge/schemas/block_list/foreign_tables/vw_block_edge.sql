-- 本體在 event 庫的 block_list.vw_block_edge：黑名單交給 Cloudflare 的形狀，一種一列
CREATE FOREIGN TABLE block_list.vw_block_edge (
    type character varying,
    items jsonb,
    expression text,
    wake_at timestamp with time zone
)
SERVER event
OPTIONS (schema_name 'block_list', table_name 'vw_block_edge');

COMMENT ON FOREIGN TABLE block_list.vw_block_edge IS '黑名單交給 Cloudflare 的形狀（本體在 event 庫）：items 整份換掉 IP 清單；rule 換掉每個網域擋黑名單那條規則的條件；wake 是下一筆到期的時刻。';

GRANT SELECT ON block_list.vw_block_edge TO kunigo;
