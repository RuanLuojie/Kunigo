-- 還沒變成訂單的案件：開案件、復原取消、退回上一階段時，看客戶是不是已經有一張
CREATE OR REPLACE FUNCTION pm.open_case(customer_id integer, case_id integer DEFAULT NULL) RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT '這個客戶已經有一張還沒變成訂單的案件' WHERE EXISTS (SELECT 1 FROM pm.vw_pm AS c WHERE c.type = 'customer' AND c.id = open_case.customer_id::text AND c.open)
       AND NOT EXISTS (SELECT 1 FROM pm.vw_pm AS c WHERE c.type = 'case' AND c.id = open_case.case_id::text AND c.order_no IS NOT NULL);
$$;

COMMENT ON FUNCTION pm.open_case(integer, integer) IS '一個客戶（customer_id，customer 的 company 那一列）已經有一張還沒變成訂單、沒取消的案件時回原因，沒有的回空的：一個客戶同時只有一張；case_id 是要從取消回來的那一張，已經是訂單的不算；開案件（request.check_request）、復原取消（pm.only_undo）、把取消的案件退回上一階段（pm.check_pm）都問它。';

GRANT EXECUTE ON FUNCTION pm.open_case(integer, integer) TO kunigo;
