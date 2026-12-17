-- 往來紀錄的編號與時刻：沒帶 id 的那幾則補上流水號與寫入的時刻，已經有的不動。寫入端只管把整份陣列寫回。
CREATE FUNCTION request.number_request_message() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.messages := coalesce((SELECT jsonb_agg(CASE WHEN x.e ? 'id' THEN x.e
                                                    ELSE jsonb_build_object('message_type', 'text', 'body', '', 'delivered', false)
                                                         || x.e
                                                         || jsonb_build_object('id', nextval('request.request_message_seq')::integer, 'created_at', now()) END
                                         ORDER BY x.n)
                                FROM jsonb_array_elements(NEW.messages) WITH ORDINALITY AS x(e, n)), '[]'::jsonb);
    RETURN NEW;
END;
$$;

