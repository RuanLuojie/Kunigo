-- 還能不能復原：照那件事做下去的時刻算，過了時間就不能
CREATE OR REPLACE FUNCTION public.can_undo(made timestamp with time zone) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
    SELECT made > now() - make_interval(secs => public.undo_seconds() + 5);
$$;

COMMENT ON FUNCTION public.can_undo(timestamp with time zone) IS '那件事（made 是做下去的時刻）還在可以復原的時間內：畫面上留 public.undo_seconds() 秒，多留 5 秒給送出的路上；made 是空的回空的。清單的「能不能復原」和刪掉那一列的觸發器都問它。';
