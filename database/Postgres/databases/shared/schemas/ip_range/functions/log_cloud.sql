-- 雲端機房的紀錄：管理員新增、移除了哪一家，在監控台設定的「防火牆」記一筆
CREATE OR REPLACE FUNCTION ip_range.log_cloud() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    PERFORM event_log.log_change('service', 'rules', '防火牆', 'update', jsonb_build_array(jsonb_build_object('name', '雲端機房',
        'from', CASE TG_OP WHEN 'DELETE' THEN OLD.name || ' AS' || OLD.asn ELSE '' END,
        'to', CASE TG_OP WHEN 'INSERT' THEN NEW.name || ' AS' || NEW.asn ELSE '' END)));
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION ip_range.log_cloud() IS '管理員新增、移除一家雲端機房時記一筆紀錄：新增的 from 是空的，移除的 to 是空的。';
