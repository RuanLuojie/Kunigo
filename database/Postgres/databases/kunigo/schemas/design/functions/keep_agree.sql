-- 放回客戶的確認：案件的退回按了復原時，那一次收回的確認照樣算
CREATE OR REPLACE FUNCTION design.keep_agree(p_request integer, p_at timestamp with time zone) RETURNS void LANGUAGE sql AS $$
    DELETE FROM design.design d WHERE d.type = 'cancel' AND d.request_id = p_request AND d.actor_no IS NOT NULL AND d.created_at = p_at;
$$;

COMMENT ON FUNCTION design.keep_agree(integer, timestamp with time zone) IS '案件的退回復原了（pm 的觸發器 pm_turn_agree 呼叫）：刪掉那一次退回記的取消確認，兩列在同一次寫入，時刻一樣。';
