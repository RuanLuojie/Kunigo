-- 檔案大小：一次寫的一則帶的檔，合計不能超過上限
CREATE OR REPLACE FUNCTION public.files_fault(size bigint) RETURNS text
    LANGUAGE sql IMMUTABLE
    AS $$
    SELECT CASE WHEN files_fault.size > 20 * 1024 * 1024 THEN '檔案合計最多 20MB' END;
$$;

COMMENT ON FUNCTION public.files_fault(bigint) IS '一則帶的檔合計多少位元組，超過 20MB 時回原因，沒超過回空的；案件的對話和樣品（pm.check_said）、樣品的留言（design.check_said）都問它。';

GRANT EXECUTE ON FUNCTION public.files_fault(bigint) TO kunigo;
