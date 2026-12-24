-- 帶來一項內容：新版的起始資料放進去之前問，沒帶來過才放
CREATE OR REPLACE FUNCTION update.offer(kind text, code text) RETURNS boolean
    LANGUAGE sql
    AS $$
    WITH made AS (
        INSERT INTO update.update (type, kind, code) VALUES ('offer', offer.kind, offer.code) ON CONFLICT DO NOTHING RETURNING id
    )
    SELECT EXISTS (SELECT 1 FROM made);
$$;

COMMENT ON FUNCTION update.offer(text, text) IS '起始資料（seed）每一項放進去之前呼叫：第一次帶來的記一列 offer、回 true；帶來過的回 false，所以架站的人移除的，更新之後不會回來。';
