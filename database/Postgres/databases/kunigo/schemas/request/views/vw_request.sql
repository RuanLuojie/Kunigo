-- 服務單清單：讓別的主題讀得到每一張單
CREATE VIEW request.vw_request WITH (security_invoker = true) AS
 SELECT t.id,
        t.request_no,
        t.type,
        t.parent_id,
        t.party_id,
        t.owner_no,
        t.subject,
        t.account_id,
        t.created_at,
        t.updated_at
   FROM request.request t;

COMMENT ON VIEW request.vw_request IS '每一張單，欄位和 request 一樣；別的主題讀單讀這一支。';

COMMENT ON COLUMN request.vw_request.id IS '這一列的識別碼。';

COMMENT ON COLUMN request.vw_request.request_no IS '單號＝種類代碼-年份四碼流水號，例 T-20260001；新增時由觸發器接成，每種單每年從 0001 起算。';

COMMENT ON COLUMN request.vw_request.type IS '單的種類代碼，也是單號字首；種類會增加，選單從既有資料去重。';

COMMENT ON COLUMN request.vw_request.parent_id IS '從哪一張案件來的：[O] T 那一列。';

COMMENT ON COLUMN request.vw_request.party_id IS '哪一個客戶的單：指 customer 的一列。';

COMMENT ON COLUMN request.vw_request.owner_no IS '負責處理的人，存 AD。';

COMMENT ON COLUMN request.vw_request.subject IS '這張單在清單上的那一行：客戶想做的項目。';

COMMENT ON COLUMN request.vw_request.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

COMMENT ON COLUMN request.vw_request.created_at IS '開單的時刻。';

COMMENT ON COLUMN request.vw_request.updated_at IS '最後一次改動的時刻。';

GRANT SELECT ON request.vw_request TO kunigo;
