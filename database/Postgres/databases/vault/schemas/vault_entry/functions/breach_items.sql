-- 外洩檢查要查的每一組：用 vault 庫設定裡的私鑰（app.breach_private_key，base64）解開指紋；只解現在這一版鑰匙鎖的
-- 庫的設定還沒放鑰匙（還沒用 One Password）就什麼都不回
-- 解不開的（不是用這把鑰匙鎖的）跳過、不擋其他組；跳過幾組由 skipped 那一列回報（id 是空的）
CREATE FUNCTION vault_entry.breach_items() RETURNS TABLE (id integer, sha1 text) LANGUAGE plpgsql STABLE AS $$
DECLARE
    item record;
    skipped integer := 0;
BEGIN
    IF NULLIF(current_setting('app.breach_private_key', true), '') IS NULL OR NULLIF(current_setting('app.breach_key_version', true), '') IS NULL THEN
        RETURN;
    END IF;
    FOR item IN
        SELECT v.id, v.breach_sealed
          FROM vault_entry.vw_vault AS v
         WHERE v.type = 'item'
           AND v.breach_key_version = current_setting('app.breach_key_version')::integer
    LOOP
        BEGIN
            id := item.id;
            sha1 := vault_entry.pgp_pub_decrypt(item.breach_sealed, decode(current_setting('app.breach_private_key'), 'base64'));
            RETURN NEXT;
        EXCEPTION WHEN OTHERS THEN
            skipped := skipped + 1;
        END;
    END LOOP;
    IF skipped > 0 THEN
        id := NULL;
        sha1 := 'skipped:' || skipped;
        RETURN NEXT;
    END IF;
END;
$$;

COMMENT ON FUNCTION vault_entry.breach_items() IS '外洩檢查要查的每一組：id 和解開的 SHA-1（十六進位大寫）；只回現在這一版鑰匙鎖得開的。解不開的跳過，最後多一列 id 空、sha1 是「skipped:<組數>」，給 Worker 記下來。';
