-- Kunigo.EdgeJob 連 Cloudflare 用的連線資訊，權杖解開
CREATE VIEW connection.vw_connection WITH (security_invoker = true) AS
SELECT c.id,
       c.type,
       c.name,
       c.url,
       connection.pgp_sym_decrypt(c.secret, current_setting('app.edge_key')) AS secret,
       c.settings,
       c.is_active,
       c.created_at,
       c.updated_at
  FROM connection.connection AS c;

COMMENT ON VIEW connection.vw_connection IS 'Kunigo.EdgeJob 連 Cloudflare 用的連線資訊；secret 是解開的權杖。';

COMMENT ON COLUMN connection.vw_connection.secret IS '[cloudflare] API 權杖，解開的原文。';

GRANT SELECT ON connection.vw_connection TO kunigo;
