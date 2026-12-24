-- 階段能做什麼：一個動作在案件現在的階段能不能做，不能做就寫出哪幾個階段才能
CREATE OR REPLACE FUNCTION pm.stage_fault(stage text, act text, ending text DEFAULT '才能做這個動作') RETURNS text
    LANGUAGE sql STABLE
    AS $$
    SELECT '階段是' || string_agg('「' || s.name || '」', '' ORDER BY s.size) FILTER (WHERE s.rule -> 'acts' ? stage_fault.act) || '的案件' || stage_fault.ending
      FROM pm.pm AS s
     WHERE s.type = 'stage'
    HAVING NOT COALESCE(bool_or(s.rule -> 'acts' ? stage_fault.act) FILTER (WHERE s.body = stage_fault.stage), false);
$$;

COMMENT ON FUNCTION pm.stage_fault(text, text, text) IS '案件在 stage 這個階段不能做 act 這個動作時回原因，寫出哪幾個階段才能；能做的回空的；ending 是那一句的後半。能做什麼照 pm 的 stage 那幾列（rule 的 acts）；案件（pm.check_pm）、報價（quotation.check_quotation）、樣品確認（design.check_design）都問它。';

GRANT EXECUTE ON FUNCTION pm.stage_fault(text, text, text) TO kunigo;
