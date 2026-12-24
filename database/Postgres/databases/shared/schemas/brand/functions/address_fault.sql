-- 網域哪裡沒接對：照這個網址最近一次檢查，寫出原因和要補的那一行
CREATE OR REPLACE FUNCTION brand.address_fault(address text) RETURNS TABLE(reason text, remedy text, asked_at timestamp with time zone, is_shut boolean)
    LANGUAGE sql STABLE
    AS $$
    SELECT f.reason, f.remedy, a.created_at, f.place < 3 AND brand.host_of('http://' || r.host) IS DISTINCT FROM 'localhost'
      FROM (SELECT 1) AS one
      LEFT JOIN LATERAL (SELECT e.notice_token, e.created_at FROM event_log.vw_event_log AS e
                          WHERE (e.type)::text = 'address_ask' AND (e.target)::text = address_fault.address ORDER BY e.id DESC LIMIT 1) AS a ON true
      LEFT JOIN LATERAL (SELECT e.host, e.ip_address FROM event_log.vw_event_log AS e
                          WHERE (e.type)::text = 'address' AND (e.target)::text = address_fault.address AND e.notice_token = a.notice_token LIMIT 1) AS r ON true
     CROSS JOIN LATERAL (VALUES (1, r.host IS NULL, '這個網址打不開 Kunigo', '先把網域轉到 Kunigo，做法在 README 的「接上網域」'),
                                (2, brand.host_of('http://' || r.host) IS DISTINCT FROM brand.host_of(address_fault.address), '接網域的程式沒有帶訪客打的網域', '在轉到 Kunigo 的設定補一行，nginx 是 proxy_set_header Host $host;'),
                                (3, r.ip_address <<= '192.0.2.0/24' OR ip_range.is_ours(r.ip_address), '接網域的程式沒有帶訪客的 IP', '在轉到 Kunigo 的設定補一行，nginx 是 proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;')) AS f(place, wrong, reason, remedy)
     WHERE f.wrong AND address_fault.address !~* '^http://localhost(:\d+)?$'
     ORDER BY f.place LIMIT 1;
$$;

COMMENT ON FUNCTION brand.address_fault(text) IS '一個網址（站台網址）接得對不對，照最近一次檢查：沒接對是一列，reason 是原因、remedy 是要補的那一行、asked_at 是那一次檢查的時刻（沒檢查過是空的），is_shut 是用這個網址進不了站台；接對了、這台電腦直接開的 http://localhost 沒有列。檢查時瀏覽器寫的假位址在 192.0.2.0/24，認出來的訪客是它，就是接網域的程式沒有帶訪客的 IP。';

GRANT EXECUTE ON FUNCTION brand.address_fault(text) TO kunigo;
