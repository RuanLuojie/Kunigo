-- 需求查詢：讓 PM 拿一句話從需求裡找出相關的那幾行原文
CREATE OR REPLACE FUNCTION pm.need_find(p_plan bigint, p_said text, p_vector text, p_model character varying) RETURNS jsonb
    LANGUAGE sql
    STABLE
    AS $$
WITH line AS MATERIALIZED (
    SELECT (n.id)::bigint AS id, n.name, n.size, n.body, e.vector, e.model AS vector_model
      FROM pm.vw_pm n
      LEFT JOIN embedding.vw_embedding e ON e.type = 'embedding' AND e.source_table = 'pm' AND e.source_id = (n.id)::bigint
     WHERE n.type = 'need' AND n.parent_id = p_plan
), counted AS (
    SELECT count(*)::integer AS total, (count(*) FILTER (WHERE l.vector_model = p_model))::integer AS ready FROM line l
), asked AS (
    SELECT l.* FROM line l, counted c WHERE COALESCE(p_said, '') <> '' AND p_vector IS NOT NULL AND c.ready = c.total
), word AS (
    SELECT a.id, w.word, count(*)::double precision AS n FROM asked a, pm.need_words(a.name || '：' || a.body) AS w(word) GROUP BY a.id, w.word
), length AS (
    SELECT a.id, COALESCE(sum(w.n), 0) AS n FROM asked a LEFT JOIN word w ON w.id = a.id GROUP BY a.id
), stat AS (
    SELECT GREATEST(1, count(*))::double precision AS total, GREATEST(1, COALESCE(sum(g.n), 0) / GREATEST(1, count(*))) AS average FROM length g
), rare AS (
    SELECT w.word, count(*)::double precision AS lines FROM word w GROUP BY w.word
), keyword AS (
    SELECT w.id, sum(ln(1 + (s.total - r.lines + 0.5) / (r.lines + 0.5)) * w.n * (1.2 + 1) / (w.n + 1.2 * (1 - 0.75 + 0.75 * g.n / s.average))) AS score
      FROM word w JOIN rare r ON r.word = w.word JOIN length g ON g.id = w.id, stat s
     WHERE w.word IN (SELECT q.word FROM pm.need_words(p_said) AS q(word))
     GROUP BY w.id
), query AS (
    SELECT string_to_array(btrim(p_vector, '[]'), ',')::double precision[] AS v
), ranked AS (
    SELECT a.id, a.name, a.size, a.body,
           0.9 * (SELECT sum(x * y) FROM unnest(string_to_array(btrim(a.vector, '[]'), ',')::double precision[], q.v) AS u(x, y))
           + 0.1 * COALESCE(k.score / NULLIF(max(k.score) OVER (), 0), 0) AS score
      FROM asked a LEFT JOIN keyword k ON k.id = a.id, query q
), placed AS (
    SELECT r.*, row_number() OVER (ORDER BY r.score DESC, r.size) AS place, max(r.score) OVER () >= 0.45 AS sure, max(r.score) OVER () AS top FROM ranked r
), chosen AS (
    SELECT p.* FROM placed p WHERE (p.sure AND p.score >= p.top - 0.06 AND p.place <= 5) OR (NOT p.sure AND p.place <= 3)
), head AS (
    SELECT DISTINCT ON (l.name) l.name, l.size, l.body FROM line l ORDER BY l.name, l.size
), block AS (
    SELECT c.name, min(c.place) AS place, bool_and(c.sure) AS sure, h.body AS purpose,
           COALESCE(jsonb_agg(jsonb_build_object('text', c.body) ORDER BY c.size) FILTER (WHERE c.size <> h.size), '[]'::jsonb) AS lines
      FROM chosen c JOIN head h ON h.name = c.name
     GROUP BY c.name, h.body, h.size
)
SELECT jsonb_build_object(
           'total', c.total,
           'ready', c.ready,
           'open', COALESCE(p_plan, 0) <> 0 AND c.ready = c.total,
           'hint', CASE WHEN COALESCE(p_plan, 0) = 0 THEN '先放 PLAN，才能問'
                        WHEN c.ready < c.total THEN format('需求整理中 %s／%s 行，好了才能問', c.ready, c.total)
                        ELSE '客戶問題，例：什麼時候可以上線' END,
           'empty_text', CASE WHEN COALESCE(p_plan, 0) = 0 THEN '這個案件還沒有需求；程式設計師按「放 PLAN」放上來' ELSE '還沒有問過；在下面打客戶問題' END,
           'found', CASE WHEN COALESCE(p_said, '') <> '' AND p_vector IS NOT NULL AND c.ready = c.total
                         THEN (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', b.name, 'purpose', b.purpose, 'lines', b.lines, 'sure', b.sure) ORDER BY b.place), '[]'::jsonb) FROM block b) END)
  FROM counted c;
$$;

COMMENT ON FUNCTION pm.need_find(bigint, text, text, character varying) IS '需求查詢：從一份需求裡找出和問的那一句相關的那幾行原文，也回整理好幾行（total、ready）、現在能不能問（open）、輸入框裡的提示（hint）、還沒問過時畫面寫的那一句（empty_text）；p_plan 是 0 或空的是這個案件還沒有需求。';
