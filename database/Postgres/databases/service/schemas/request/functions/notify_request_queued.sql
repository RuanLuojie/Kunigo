-- 走流程的單，節點、等待或狀態一變，就在 flow_queued 通道叫醒 n8n；要做哪幾張由 n8n 自己查。
CREATE FUNCTION request.notify_request_queued() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM pg_notify('flow_queued', NEW.id::text);
    RETURN NULL;
END;
$$;

