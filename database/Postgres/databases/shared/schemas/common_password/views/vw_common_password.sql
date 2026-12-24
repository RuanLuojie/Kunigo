-- 常見密碼：設密碼時查這一組是不是很多人用
CREATE VIEW common_password.vw_common_password WITH (security_invoker = true) AS
SELECT c.id, c.type, c.value
  FROM common_password.common_password AS c;

COMMENT ON VIEW common_password.vw_common_password IS '最常見的 10 萬個密碼，一組一列。';

COMMENT ON COLUMN common_password.vw_common_password.id IS '流水號，越常見的越前面。';

COMMENT ON COLUMN common_password.vw_common_password.type IS 'common＝很多人用的密碼。';

COMMENT ON COLUMN common_password.vw_common_password.value IS '[common] 那一組密碼，英文字母都是小寫。';

GRANT SELECT ON common_password.vw_common_password TO kunigo;
