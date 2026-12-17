-- 每一張單，欄位和 request 一樣；別的主題讀單讀這一支。
CREATE VIEW request.vw_request WITH (security_invoker = true) AS
 SELECT t.id,
        t.request_no,
        t.type,
        t.status,
        t.party_id,
        t.applicant_no,
        t.owner_no,
        t.channel,
        t.subject,
        t.data,
        t.messages,
        t.flow_code,
        t.node_code,
        t.waiting_nos,
        t.waiting_back,
        t.actions,
        t.closed_at,
        t.account_id,
        t.created_at,
        t.updated_at
   FROM request.request t;

COMMENT ON VIEW request.vw_request IS '每一張單，欄位和 request 一樣；別的主題讀單讀這一支。';

COMMENT ON COLUMN request.vw_request.id IS '這一列的識別碼。';

COMMENT ON COLUMN request.vw_request.request_no IS '單號＝種類代碼-年份四碼流水號，例 T-20260001；新增時由觸發器接成，每種單每年從 0001 起算。';

COMMENT ON COLUMN request.vw_request.type IS '單的種類代碼，也是單號字首；種類會增加，選單從既有資料去重。';

COMMENT ON COLUMN request.vw_request.status IS '處理到哪裡，代碼見 request.fixed_option() 裡屬於這種單的 status；新增沒給就是第一格。';

COMMENT ON COLUMN request.vw_request.party_id IS '外部的人提的單：指 customer 的一個人。';

COMMENT ON COLUMN request.vw_request.applicant_no IS '內部人員提的單：申請人的 AD；客戶提的單是空的。';

COMMENT ON COLUMN request.vw_request.owner_no IS '負責處理的人，存 AD。';

COMMENT ON COLUMN request.vw_request.channel IS '從哪個管道進來：email、web，業務在後台開的是 backoffice；回覆客戶時照原管道回。內部的單是空的。';

COMMENT ON COLUMN request.vw_request.subject IS '這張單在清單上的那一行：服務單是客戶的第一段文字。';

COMMENT ON COLUMN request.vw_request.data IS '這種單才有的欄位，一個欄位一個鍵。[T] severity_code、project_type_code、budget_code（代碼見 request.fixed_option()）、category（分類名稱，選單從既有資料去重）、resolution（怎麼處理的）。';

COMMENT ON COLUMN request.vw_request.messages IS '這張單的往來紀錄，一則一個元素：{"id", "direction": in／out／note, "channel": email／web／backoffice, "message_type"（客戶傳來的是 text／image 等，我們排出的通知是範本代碼）, "body", "file_name", "author_no", "delivered", "detail", "created_at"}。';

COMMENT ON COLUMN request.vw_request.flow_code IS '[F] 走哪一條簽核流程，指 kunigo_flow 裡 flow 列的 code；表單選定申請類別後送出時寫上，沒選就是 Catch_All。';

COMMENT ON COLUMN request.vw_request.node_code IS '[F] 目前停在流程的哪一個節點；還沒送出是空的。';

COMMENT ON COLUMN request.vw_request.waiting_nos IS '[F] 現在在等誰回結果：人員的 AD，或一種節點的代碼（email／check，交給 n8n）；全部人的節點每送出一位就少一位；結束時是空陣列；還沒送出或不走簽核的單是空的（null）。';

COMMENT ON COLUMN request.vw_request.waiting_back IS '加簽出去之前等的是誰；被加簽的人簽完就回到他們，回去之後清空。';

COMMENT ON COLUMN request.vw_request.actions IS '[F] 簽核歷程，一則一個元素，只增不改；寫入端接上這一次的那一則後整份寫回，沒帶 id 的由觸發器補上編號與時刻：{"id", "action": 回的結果（send／return／yes／no／done）, "actor_no": 誰回的（人員的 AD，或功能的代碼）, "remark": 說明, "node_code": 在哪個節點做的, "result": 走了哪一種去向, "next_code": 走到哪個節點, "waiting_nos": 全部人的節點還在等誰, "mail_to", "subject", "body": n8n 寄出的信, "detail": 沒有照做的原因, "created_at"}。';

COMMENT ON COLUMN request.vw_request.closed_at IS '結案的時刻。由觸發器照狀態寫；重新開啟就清空。';

COMMENT ON COLUMN request.vw_request.account_id IS '看得到這一列的帳號編號（principal 的 id）；空的是每個人都看得到。';

COMMENT ON COLUMN request.vw_request.created_at IS '開單的時刻。';

COMMENT ON COLUMN request.vw_request.updated_at IS '最後一次改動的時刻。';

GRANT SELECT ON request.vw_request TO kunigo;
