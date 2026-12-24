-- 原本的本人信箱：7 天內第一次換信箱的那一列，要換回去、要通知都照它
CREATE OR REPLACE FUNCTION access_key.mailbox_first(who text) RETURNS TABLE(id integer, code text, email text, target_code text, token text, created_at timestamp with time zone)
    LANGUAGE sql STABLE
    AS $$
    SELECT k.id, (k.code)::text, (k.email)::text, (k.target_code)::text, (k.revoke_token)::text, k.created_at
      FROM access_key.access_key AS k
     WHERE (k.type)::text = 'mailbox' AND (k.owner_no)::text = mailbox_first.who AND k.created_at > now() - interval '7 days'
       AND NOT EXISTS (SELECT 1 FROM access_key.access_key AS b WHERE (b.type)::text = 'mailbox_back' AND (b.owner_no)::text = mailbox_first.who AND b.id > k.id)
     ORDER BY k.id
     LIMIT 1;
$$;

COMMENT ON FUNCTION access_key.mailbox_first(text) IS '人員 who（AD）7 天內、上一次按「不是我」換回之後，第一次換本人信箱的那一列：email 是換之前的信箱，target_code 是按的人的票，token 是「不是我」連結的權杖；沒換過就沒有列。';
