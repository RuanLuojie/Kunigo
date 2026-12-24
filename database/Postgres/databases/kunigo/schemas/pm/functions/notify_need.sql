-- 需求變動通知：需求多了一行、改了一行時叫醒站台，讓它馬上補向量
CREATE OR REPLACE FUNCTION pm.notify_need() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_notify('embedding_queued', '');
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION pm.notify_need() IS 'pm 新增、改了一列 need 之後（觸發器 pm_notify_need）：在 embedding_queued 通道叫醒站台補向量；站台沒收到也每 60 秒自己查一次待轉的。';
