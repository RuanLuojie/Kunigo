-- 算好的向量：別的庫從自己那邊把這一支掛成外部表，讀自己來源的那幾列；向量以文字給，讀的庫不用裝 vector 擴充。
CREATE VIEW embedding.vw_embedding WITH (security_invoker = true) AS
 SELECT (e.id)::integer AS id,
    (e.source_db)::character varying(40) AS source_db,
    (e.source_table)::character varying(60) AS source_table,
    (e.source_id)::bigint AS source_id,
    (e.purpose)::character varying(20) AS purpose,
    (e.text)::text AS text,
    (e.model)::character varying(100) AS model,
    (e.vector)::text AS vector,
    (e.created_at)::timestamp with time zone AS created_at,
    (e.updated_at)::timestamp with time zone AS updated_at
   FROM embedding.embedding e;

COMMENT ON VIEW embedding.vw_embedding IS '算好的向量，一段文字一列；別的庫掛成外部表，照 source_db、source_table、source_id 讀自己來源的那幾列。';

COMMENT ON COLUMN embedding.vw_embedding.id IS '流水號。';

COMMENT ON COLUMN embedding.vw_embedding.source_db IS '來源在哪一個庫。';

COMMENT ON COLUMN embedding.vw_embedding.source_table IS '來源是哪一張表。';

COMMENT ON COLUMN embedding.vw_embedding.source_id IS '來源是那張表的哪一列。';

COMMENT ON COLUMN embedding.vw_embedding.purpose IS '轉向量時的用途：classification 分類；document 被查的文件。';

COMMENT ON COLUMN embedding.vw_embedding.text IS '轉成向量的原文。';

COMMENT ON COLUMN embedding.vw_embedding.model IS '用哪一個模型轉的；和站台現在的模型不同的還沒重轉，不能拿來比。';

COMMENT ON COLUMN embedding.vw_embedding.vector IS '向量寫成文字：[第 1 個數,第 2 個數,…]，768 個。';

COMMENT ON COLUMN embedding.vw_embedding.created_at IS '建立的時刻。';

COMMENT ON COLUMN embedding.vw_embedding.updated_at IS '最後改動的時刻；重轉時更新。';

GRANT SELECT ON embedding.vw_embedding TO kunigo;
