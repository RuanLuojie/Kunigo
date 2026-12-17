-- 要轉成向量的每一列：一段 UNION 一種來源，原文怎麼組在這裡決定；連同已經轉過的那一列（編號、原文與模型），讀的一方比對出要不要重轉、整列寫回。
CREATE VIEW embedding.vw_embedding_source WITH (security_invoker = true) AS
-- 需求的一行（service 的 pm）：原文是那一段的名稱接那一行，查的時候關鍵字也照這一串比
 SELECT (e.id)::integer AS embedding_id,
    ('service')::character varying(40) AS source_db,
    ('pm')::character varying(60) AS source_table,
    (n.id)::bigint AS source_id,
    ('document')::character varying(20) AS purpose,
    (COALESCE(n.name, '') || '：' || COALESCE(n.body, ''))::text AS text,
    (e.text)::text AS embedded_text,
    (e.model)::character varying(100) AS embedded_model
   FROM pm.vw_pm n
   LEFT JOIN embedding.embedding e ON e.source_db = 'service' AND e.source_table = 'pm' AND e.source_id = (n.id)::bigint
  WHERE n.type = 'need';

COMMENT ON VIEW embedding.vw_embedding_source IS '要轉成向量的每一列與它的原文；Vector 讀它，原文或模型和 embedding 裡的不同、或還沒有向量的就轉。現在的來源：service 的需求（pm 的 need 列）；加一種來源就是在這裡加一段 UNION。';

COMMENT ON COLUMN embedding.vw_embedding_source.embedding_id IS 'embedding 裡那一列的編號；還沒轉過是空的。';

COMMENT ON COLUMN embedding.vw_embedding_source.source_db IS '來源在哪一個庫。';

COMMENT ON COLUMN embedding.vw_embedding_source.source_table IS '來源是哪一張表。';

COMMENT ON COLUMN embedding.vw_embedding_source.source_id IS '來源是那張表的哪一列。';

COMMENT ON COLUMN embedding.vw_embedding_source.purpose IS '轉向量時的用途：classification 分類；document 被查的文件。';

COMMENT ON COLUMN embedding.vw_embedding_source.text IS '來源現在的原文。';

COMMENT ON COLUMN embedding.vw_embedding_source.embedded_text IS 'embedding 裡記的原文；還沒轉過是空的。';

COMMENT ON COLUMN embedding.vw_embedding_source.embedded_model IS 'embedding 裡記的模型；還沒轉過是空的。';

GRANT SELECT ON embedding.vw_embedding_source TO kunigo;
