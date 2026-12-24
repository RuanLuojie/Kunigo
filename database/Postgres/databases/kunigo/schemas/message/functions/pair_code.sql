-- 兩個人的對話的代號：同樣兩個人算出同一個數，讓一個對話的每一列一次找齊
CREATE OR REPLACE FUNCTION message.pair_code(people integer[]) RETURNS bigint LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT -(people[1]::bigint * 4294967296 + COALESCE(people[2], 0));
$$;

COMMENT ON FUNCTION message.pair_code(integer[]) IS '一對一的對話的代號：兩個人的帳號編號（小的在前）合成一個負數，不會跟群組的編號一樣；跟自己的對話只有自己一個。';
