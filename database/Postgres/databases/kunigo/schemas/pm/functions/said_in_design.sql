-- 樣品確認的動靜：客戶在樣品確認做了一件事，讓開發在跟開發的對話看到
CREATE OR REPLACE FUNCTION pm.said_in_design(p_request integer, p_design bigint, p_name character varying, p_body text) RETURNS void LANGUAGE sql AS $$
    INSERT INTO pm.pm (type, request_id, name, design_id, body) VALUES ('chat', p_request, p_name, p_design, p_body);
$$;

COMMENT ON FUNCTION pm.said_in_design(integer, bigint, character varying, text) IS '客戶在 Design 寫了留言、回覆，或確認、取消確認：在跟開發的對話接一則（design_id 指到 design 那一列）。';
