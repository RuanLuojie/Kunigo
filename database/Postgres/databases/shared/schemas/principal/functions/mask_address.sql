-- 遮住信箱：安全信上認得出是哪一個信箱，看不到完整的
CREATE OR REPLACE FUNCTION principal.mask_address(address text) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT left(address, 1) || '***' || substring(address FROM '@[^@]*$');
$$;

COMMENT ON FUNCTION principal.mask_address(text) IS '只露第一個字和 @ 後面，例：b***@example.com。';
