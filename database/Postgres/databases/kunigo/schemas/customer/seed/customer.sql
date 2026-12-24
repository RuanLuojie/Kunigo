-- 客戶的來源：客戶從哪裡來，一種一列；多一種就多一列
INSERT INTO customer.customer (type, name)
SELECT 'source', v.name
  FROM unnest(ARRAY['接案平台', '官網洽詢', '自行開發']) WITH ORDINALITY AS v(name, n)
 WHERE NOT EXISTS (SELECT 1 FROM customer.customer AS s WHERE s.type = 'source')
 ORDER BY v.n;
