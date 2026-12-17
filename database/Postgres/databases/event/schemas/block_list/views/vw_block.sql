CREATE VIEW block_list.vw_block WITH (security_invoker = true) AS
 SELECT type,
    value,
    reason,
    expires_at
   FROM block_list.block_list b
  WHERE lifted_at IS NULL AND ((expires_at IS NULL) OR (expires_at > now()));

COMMENT ON VIEW block_list.vw_block IS '還擋著的每一個對象：沒有解除，而且是永久的或期限還沒到的；站台每一次請求照 type 比對這一次請求的那一欄（ip 比位址、network 比網段包不包含位址，其他比同名的欄），對得上就回 403；登入時比對帳號、信箱、信箱的網域，對得上就不放行。';

COMMENT ON COLUMN block_list.vw_block.type IS '擋的是哪一種：ip、network、account、email_domain，或 event_log 的那一欄（例 country、user_agent、target、path、asn）。';

COMMENT ON COLUMN block_list.vw_block.value IS '擋的值；network 是網段（例 203.0.113.0/24）。';

COMMENT ON COLUMN block_list.vw_block.reason IS '為什麼擋：命中的規則名稱或人工寫的原因。';

COMMENT ON COLUMN block_list.vw_block.expires_at IS '擋到什麼時候；空的是永久。';

GRANT SELECT ON block_list.vw_block TO kunigo;
