-- 登入時要檢查的網址：管得到設定的人這一次登入還沒檢查過的站台網址
CREATE OR REPLACE FUNCTION brand.due_address() RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT (b.site)::text
      FROM brand.vw_brand AS b
     WHERE b.site !~* '^http://localhost(:\d+)?$'
       AND NULLIF(current_setting('app.login', true), '') IS NOT NULL
       AND asset_registry.can_press(NULLIF(current_setting('app.account_id', true), '')::integer, 'Watch/Index.Settings')
       AND NOT EXISTS (SELECT 1 FROM event_log.vw_event_log AS e WHERE (e.type)::text = 'address_ask' AND (e.device)::text = current_setting('app.login', true));
$$;

COMMENT ON FUNCTION brand.due_address() IS '登入的人這一次登入要檢查的站台網址；管不到監控台的設定、這一次登入檢查過了、站台網址是這台電腦直接開的，都是空的。';

GRANT EXECUTE ON FUNCTION brand.due_address() TO kunigo;
