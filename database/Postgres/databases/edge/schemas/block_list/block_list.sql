-- 主題 block_list：黑名單（本體在 event 庫，這裡只放連過去的外部表）
CREATE SCHEMA block_list;

COMMENT ON SCHEMA block_list IS '黑名單';

GRANT USAGE ON SCHEMA block_list TO kunigo;
