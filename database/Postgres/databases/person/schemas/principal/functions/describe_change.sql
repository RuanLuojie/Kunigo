-- 紀錄列（change）寫的改動，換成給人看的樣子：一個欄位一項，name 是欄位的名稱、from 是舊值、to 是新值；沒有值寫「—」
-- 欄位的名稱照改的是哪一種（人員、角色、組織）；存 AD 的欄位換成名稱，存功能代碼的換成功能的名稱；功能代碼分成兩項：能用的功能、不能按的按鈕，沒有變的那一項不列
CREATE FUNCTION principal.describe_change(detail jsonb, target_type text) RETURNS jsonb
    LANGUAGE sql STABLE
    AS $$
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
               'name', f.label,
               'from', v.was,
               'to', v.now) ORDER BY f.seat), '[]'::jsonb)
      FROM jsonb_each(detail -> 'changes') AS c(key, value)
      JOIN (VALUES ('user', 'name', '姓名', 1), ('user', 'english_name', '英文全名', 2), ('user', 'forward_to', '本人信箱', 3), ('user', 'parent_nos', '角色', 4), ('user', 'asset_codes', '能用的功能', 5),
                   ('role', 'name', '名稱', 1), ('role', 'parent_nos', '所屬部門', 2), ('role', 'description', '說明', 3), ('role', 'asset_codes', '能用的功能', 4), ('role', 'barred_codes', '不能按的按鈕', 5),
                   ('organization', 'name', '名稱', 1), ('organization', 'parent_nos', '上層部門', 2), ('organization', 'manager_nos', '負責人', 3),
                   ('organization', 'domain', '網域', 4), ('organization', 'asset_codes', '能用的功能', 5), ('organization', 'description', '說明', 6)
           ) AS f(type, key, label, seat) ON f.type = target_type AND replace(f.key, 'barred_codes', 'asset_codes') = c.key
     CROSS JOIN LATERAL (SELECT COALESCE(NULLIF(principal.change_value(f.key, c.value -> 'from'), ''), '—') AS was, COALESCE(NULLIF(principal.change_value(f.key, c.value -> 'to'), ''), '—') AS now) AS v
     WHERE c.key <> 'asset_codes' OR v.was <> v.now;
$$;

COMMENT ON FUNCTION principal.describe_change(jsonb, text) IS '紀錄列寫的改動換成給人看的樣子：一個欄位一項（name 欄位的名稱、from 舊值、to 新值）。';
