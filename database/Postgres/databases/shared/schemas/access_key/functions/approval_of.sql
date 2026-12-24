-- 核准：一位人員的每一台裝置核准算不算數
CREATE OR REPLACE FUNCTION access_key.approval_of(who text) RETURNS TABLE(id integer, target_code text, answer_number smallint, network cidr, device_hash bytea, country text, counts boolean)
    LANGUAGE sql STABLE
    AS $$
    SELECT a.id, (a.target_code)::text, a.answer_number, ip_range.network_of(t.ip_address), t.device_hash, (t.country)::text,
           (a.answer_number = t.match_number AND EXISTS (SELECT 1 FROM access_key.access_key AS x WHERE (x.type)::text = 'login' AND (x.code)::text = (a.approved_by)::text AND (x.owner_no)::text = (t.owner_no)::text))
           OR EXISTS (SELECT 1 FROM access_key.access_key AS j
                       WHERE (j.type)::text IN ('join_code', 'setup') AND (j.code)::text = (a.approved_by)::text AND (j.owner_no)::text = (t.owner_no)::text
                         AND COALESCE(j.expires_at, 'infinity') > a.created_at
                         AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS n WHERE (n.type)::text = (j.type)::text AND (n.owner_no)::text = (j.owner_no)::text AND n.id > j.id AND n.id < a.id)
                         AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS u WHERE (u.type)::text = 'approve' AND (u.approved_by)::text = (j.code)::text AND u.id < a.id))
      FROM access_key.access_key AS a
      JOIN access_key.access_key AS t ON (t.type)::text = 'login' AND (t.code)::text = (a.target_code)::text
     WHERE (a.type)::text = 'approve' AND (a.owner_no)::text = approval_of.who;
$$;

COMMENT ON FUNCTION access_key.approval_of(text) IS '人員 who（AD）的每一次核准一列：核准的是哪一張票（target_code）、那台裝置的網段、憑證（device_hash）、國家；counts 是算數：從自己另一台裝置選對數字，或用自己最新、沒過期、沒用過的加入碼、設定連結。';
