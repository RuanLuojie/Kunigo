-- 需求查詢：拿一句話，從一份需求（PLAN）裡找出相關的那幾行原文；只照分數挑，不改寫、不回答
-- p_plan：那一份需求（放 PLAN 的那一則對話的編號）；p_said：問的那一句，空的只算整理好幾行；p_vector：問的那一句的向量（用途 query，寫成 [第 1 個數,…]）；p_model：站台現在的向量模型
-- 回 {total 全部幾行, ready 用現在的模型轉好幾行, found}；found：有問、而且每一行都轉好了才有，沒有是 null
-- found 是找到的每一段 [{name, purpose, lines: [{text}], sure}]，最相關的在前，段裡的行照需求原本的順序；sure 是 false 的是沒把握、只列最接近的
-- 每一行的分數 = 向量相似度 × 0.9 + 關鍵字分 × 0.1：向量相似度是兩個長度 1 的向量的內積；關鍵字分是 BM25（k1 1.2、b 0.75，詞的出現次數和稀少程度用這一份需求算），再除以這一次的最高分
-- 第一名 0.45 分以上算有把握，給和第一名差 0.06 以內的行、最多 5 行；沒到 0.45 給最接近的 3 行；分數照現在的向量模型調的，換模型要重調
CREATE FUNCTION pm.need_find(p_plan bigint, p_said text, p_vector text, p_model character varying) RETURNS jsonb
    LANGUAGE sql
    STABLE
    AS $$
WITH line AS MATERIALIZED (
    SELECT (n.id)::bigint AS id, n.name, n.size, n.body, n.vector, n.vector_model
      FROM pm.vw_pm n
     WHERE n.type = 'need' AND n.parent_id = p_plan
), counted AS (
    SELECT count(*)::integer AS total, (count(*) FILTER (WHERE l.vector_model = p_model))::integer AS ready FROM line l
), asked AS (
    SELECT l.* FROM line l, counted c WHERE COALESCE(p_said, '') <> '' AND p_vector IS NOT NULL AND c.ready = c.total
), word AS (
    SELECT a.id, w.word, count(*)::double precision AS n FROM asked a, pm.need_words(a.name || '：' || a.body) AS w(word) GROUP BY a.id, w.word
), length AS (
    SELECT a.id, COALESCE((SELECT sum(w.n) FROM word w WHERE w.id = a.id), 0) AS n FROM asked a
), stat AS (
    SELECT GREATEST(1, count(*))::double precision AS total, GREATEST(1, COALESCE(sum(g.n), 0) / GREATEST(1, count(*))) AS average FROM length g
), rare AS (
    SELECT w.word, count(*)::double precision AS lines FROM word w GROUP BY w.word
), keyword AS (
    SELECT g.id,
           COALESCE((SELECT sum(ln(1 + (s.total - r.lines + 0.5) / (r.lines + 0.5)) * w.n * (1.2 + 1) / (w.n + 1.2 * (1 - 0.75 + 0.75 * g.n / s.average)))
                       FROM word w JOIN rare r ON r.word = w.word
                      WHERE w.id = g.id AND w.word IN (SELECT DISTINCT q.word FROM pm.need_words(p_said) AS q(word))), 0) AS score
      FROM length g, stat s
), query AS (
    SELECT string_to_array(btrim(p_vector, '[]'), ',')::double precision[] AS v
), ranked AS (
    SELECT a.id, a.name, a.size, a.body,
           0.9 * (SELECT sum(x * y) FROM unnest(string_to_array(btrim(a.vector, '[]'), ',')::double precision[], q.v) AS u(x, y))
           + 0.1 * COALESCE(k.score / NULLIF(max(k.score) OVER (), 0), 0) AS score
      FROM asked a JOIN keyword k ON k.id = a.id, query q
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
           'found', CASE WHEN COALESCE(p_said, '') <> '' AND p_vector IS NOT NULL AND c.ready = c.total
                         THEN (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', b.name, 'purpose', b.purpose, 'lines', b.lines, 'sure', b.sure) ORDER BY b.place), '[]'::jsonb) FROM block b) END)
  FROM counted c;
$$;

COMMENT ON FUNCTION pm.need_find(bigint, text, text, character varying) IS '需求查詢：從一份需求裡找出和問的那一句相關的那幾行原文，也回整理好幾行。';
