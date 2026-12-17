-- 算好的向量：本體在 vector 庫的 embedding.vw_embedding。逐欄寫出，建立時不必連到對方。
CREATE FOREIGN TABLE embedding.vw_embedding (
    id integer,
    source_db character varying(40),
    source_table character varying(60),
    source_id bigint,
    purpose character varying(20),
    text text,
    model character varying(100),
    vector text,
    created_at timestamp with time zone,
    updated_at timestamp with time zone
)
SERVER vector
OPTIONS (schema_name 'embedding', table_name 'vw_embedding');

COMMENT ON FOREIGN TABLE embedding.vw_embedding IS '算好的向量（本體在 vector 庫），欄位的意思見那一庫的 embedding.vw_embedding；需求的一行是 source_db = service、source_table = pm、source_id = pm 那一列的編號。';

GRANT SELECT ON embedding.vw_embedding TO kunigo;
