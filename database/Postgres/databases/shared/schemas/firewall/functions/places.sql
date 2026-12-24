-- 在哪裡擋：讓黑名單的每一筆寫得出它在 Kunigo、Cloudflare 哪一邊擋著
CREATE OR REPLACE FUNCTION firewall.places() RETURNS jsonb
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN
    RETURN (SELECT COALESCE(jsonb_object_agg(f.item_id, f.place_text), '{}'::jsonb) FROM firewall.vw_firewall AS f WHERE f.type = 'entry');
END;
$$;

COMMENT ON FUNCTION firewall.places() IS '黑名單還擋著的每一筆在哪裡擋：鍵是黑名單那一筆的編號，值是畫面上的字。';

GRANT EXECUTE ON FUNCTION firewall.places() TO kunigo, edgejob;
