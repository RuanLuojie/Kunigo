-- 發一條連結或加入碼：讓一位人員拿它設密碼、加入裝置
CREATE OR REPLACE FUNCTION access_key.issue_key(kind text, owner text, code text, until timestamp with time zone) RETURNS void
    LANGUAGE sql
    AS $$
    INSERT INTO access_key.access_key (type, owner_no, code, expires_at)
    VALUES (kind, owner, issue_key.code, until);
$$;

COMMENT ON FUNCTION access_key.issue_key(text, text, text, timestamp with time zone) IS '發一條設定連結（kind 是 setup）或加入碼（join_code）給 owner 那一位：code 是連結的權杖、加入碼的雜湊，until 是到期時刻；同一位先前發的、還沒用過的一起失效。';
