-- 合併一張清單：照改的人看到的和送來的，算出他加了什麼、拿掉什麼，套在現在的清單上
CREATE OR REPLACE FUNCTION public.merge_list(latest text[], seen text[], sent text[]) RETURNS text[]
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT ARRAY(
        SELECT u.one
          FROM (SELECT l.one, l.seat, 0 AS part FROM unnest(latest) WITH ORDINALITY AS l(one, seat) WHERE l.one = ANY (COALESCE(sent, '{}')) OR l.one <> ALL (COALESCE(seen, '{}'))
                UNION ALL
                SELECT s.one, s.seat, 1 FROM unnest(sent) WITH ORDINALITY AS s(one, seat) WHERE s.one <> ALL (COALESCE(seen, '{}')) AND s.one <> ALL (COALESCE(latest, '{}'))) AS u
         ORDER BY u.part, u.seat);
$$;

COMMENT ON FUNCTION public.merge_list(text[], text[], text[]) IS '現在的清單 latest，拿掉「看到的 seen 有、送來的 sent 沒有」的，加上「sent 有、seen 沒有」的；別人在這之間加的留著、拿掉的不加回來。';
