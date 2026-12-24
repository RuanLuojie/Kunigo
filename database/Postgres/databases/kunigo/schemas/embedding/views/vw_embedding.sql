-- 向量：算好的向量讓各主題拿去做相似搜尋，還沒轉的文字讓背景補向量找得到
CREATE VIEW embedding.vw_embedding WITH (security_invoker = true) AS
 SELECT ('embedding')::character varying(20) AS type,
    (e.id)::integer AS id,
    (e.source_table)::character varying(60) AS source_table,
    (e.source_id)::bigint AS source_id,
    (e.purpose)::character varying(20) AS purpose,
    (e.text)::text AS text,
    (e.model)::character varying(100) AS model,
    '[' || array_to_string(e.vector, ',') || ']' AS vector,
    (e.created_at)::timestamp with time zone AS created_at,
    (e.updated_at)::timestamp with time zone AS updated_at
   FROM embedding.embedding e
UNION ALL
 SELECT ('source')::character varying(20) AS type,
    (e.id)::integer AS id,
    ('pm')::character varying(60) AS source_table,
    (n.id)::bigint AS source_id,
    ('document')::character varying(20) AS purpose,
    (COALESCE(n.name, '') || '：' || COALESCE(n.body, ''))::text AS text,
    (e.model)::character varying(100) AS model,
    (NULL)::text AS vector,
    (NULL)::timestamp with time zone AS created_at,
    (NULL)::timestamp with time zone AS updated_at
   FROM pm.vw_pm n
   LEFT JOIN embedding.embedding e ON e.source_table = 'pm' AND e.source_id = (n.id)::bigint
  WHERE n.type = 'need'
    AND (e.id IS NULL
      OR e.text IS DISTINCT FROM (COALESCE(n.name, '') || '：' || COALESCE(n.body, ''))
      OR e.model IS DISTINCT FROM current_setting('app.embedding_model', true));

COMMENT ON VIEW embedding.vw_embedding IS '向量主題，以 type 區分：embedding＝算好的向量，一段文字一列，各主題照 source_table、source_id 讀自己來源的那幾列；source＝待轉成向量的一列與它的原文：還沒有向量、原文和 embedding 裡的不同、或模型和站台現在的（站台開連線時寫進連線設定 app.embedding_model）不同，站台的 Vector 讀它一列一列轉。現在的來源：service 庫 pm 的需求（need）每一行。';

COMMENT ON COLUMN embedding.vw_embedding.type IS 'embedding＝算好的向量；source＝待轉成向量的一列。';

COMMENT ON COLUMN embedding.vw_embedding.id IS 'embedding 那一列的流水號；[source] 還沒轉過是空的。';

COMMENT ON COLUMN embedding.vw_embedding.source_table IS '來源是哪一張表。';

COMMENT ON COLUMN embedding.vw_embedding.source_id IS '來源是那張表的哪一列。';

COMMENT ON COLUMN embedding.vw_embedding.purpose IS '轉向量時的用途：classification 分類；document 被查的文件。';

COMMENT ON COLUMN embedding.vw_embedding.text IS '[embedding] 轉成向量的原文；[source] 來源現在的原文。';

COMMENT ON COLUMN embedding.vw_embedding.model IS '[embedding] 用哪一個模型轉的；和站台現在的模型不同的還沒重轉，不能拿來比。[source] 上次用哪一個模型轉的；還沒轉過是空的。';

COMMENT ON COLUMN embedding.vw_embedding.vector IS '[embedding] 向量寫成文字：[第 1 個數,第 2 個數,…]，768 個。';

COMMENT ON COLUMN embedding.vw_embedding.created_at IS '[embedding] 建立的時刻。';

COMMENT ON COLUMN embedding.vw_embedding.updated_at IS '[embedding] 最後改動的時刻；重轉時更新。';

GRANT SELECT ON embedding.vw_embedding TO kunigo;
