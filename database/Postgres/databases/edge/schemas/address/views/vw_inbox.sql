-- 信會進 WebMail 的每一個公司信箱和它是誰的，一個公司信箱一列：Kunigo.EdgeJob 照它把從 Cloudflare 拿回來的信寫進那個人的收件匣
--   列出：沒刪除的人員，他的公司信箱在 Workers KV 記著對照（算數的最新一筆是 forward 而且 Cloudflare 回成功；跟 vw_address 的算法一樣）
--   同一個公司信箱有兩個人（停用的和之後辦好的）：算辦好的那一個
--   一列都沒有：沒有信會存在 Cloudflare，Kunigo.EdgeJob 不去拿
CREATE VIEW address.vw_inbox WITH (security_invoker = true) AS
SELECT DISTINCT ON (lower((p.email)::text))
       (lower((p.email)::text))::character varying(320) AS email,
       p.id AS account_id
  FROM principal.vw_principal AS p
 WHERE (p.type)::text = 'user' AND p.email IS NOT NULL AND p.id IS NOT NULL AND p.state IS DISTINCT FROM 'deleted'
   AND (SELECT (a.type)::text = 'forward' AND a.status_code BETWEEN 200 AND 299
          FROM address.address AS a
         WHERE (a.type)::text IN ('forward', 'forward_delete')
           AND lower((a.local_part)::text || '@' || (a.domain)::text) = lower((p.email)::text)
           AND (a.status_code BETWEEN 200 AND 299) IS NOT FALSE
         ORDER BY a.created_at DESC, a.id
         LIMIT 1)
 ORDER BY lower((p.email)::text), (p.state = 'ready') DESC, p.ready_at DESC NULLS LAST;

COMMENT ON VIEW address.vw_inbox IS '信會進 WebMail 的每一個公司信箱和它是誰的：沒刪除的人員，公司信箱的對照記在 Workers KV；Kunigo.EdgeJob 照它把從 Cloudflare 拿回來的信寫進那個人的收件匣。';
COMMENT ON COLUMN address.vw_inbox.email IS '公司信箱，全小寫。';
COMMENT ON COLUMN address.vw_inbox.account_id IS '這個公司信箱是誰的：帳號編號（principal 的 id）。';

GRANT SELECT ON address.vw_inbox TO kunigo;
