-- 登入擋不擋：帳號、信箱、信箱的網域現在在不在黑名單上
CREATE OR REPLACE FUNCTION access_key.held_now(who text, address text, known boolean) RETURNS TABLE(step text, minutes integer)
    LANGUAGE sql STABLE
    AS $$
    SELECT CASE WHEN h.new_device_only THEN 'locked' ELSE 'blocked' END, ceil(extract(epoch FROM h.expires_at - now()) / 60)::integer
      FROM block_list.holds(jsonb_build_object('type', 'login', 'employee_no', held_now.who, 'target', held_now.address)) AS h
     WHERE NOT (h.new_device_only AND held_now.known)
     ORDER BY h.new_device_only, h.expires_at DESC NULLS FIRST
     LIMIT 1;
$$;

COMMENT ON FUNCTION access_key.held_now(text, text, boolean) IS '黑名單現在擋不擋這次登入：who 是人員 AD，address 是登入的信箱，known 是這台裝置登入過沒有。沒有列是不擋；blocked＝每一台都擋，locked＝只擋沒登入過的裝置；minutes 是再幾分鐘到期，永久的是空的。';
