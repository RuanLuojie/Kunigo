-- 寫死的選項：服務單狀態、嚴重程度、滿意度評分、專案類型、預算範圍，每一種都在 7 個以內且固定（SQL_Design〈選項〉）。
-- 畫面與資料庫函式都讀這一份；單的種類與分類會增加，從既有資料去重，不在這裡。
-- parent 是這個選項屬於哪一種單（單的種類代碼）。
CREATE FUNCTION request.fixed_option() RETURNS TABLE(kind character varying, parent character varying, code character varying, label character varying, sort_order integer, is_closed boolean, notify_template character varying)
    LANGUAGE sql IMMUTABLE
    AS $_$
    SELECT o.kind::character varying, o.parent::character varying, o.code::character varying, o.label::character varying, o.sort_order, o.is_closed, o.notify_template::character varying
      FROM (VALUES
          ('status', 'T', 'open', '待處理', 1, false, NULL),
          ('status', 'T', 'working', '處理中', 2, false, 'ticket_working'),
          ('status', 'T', 'waiting', '等客戶回覆', 3, false, 'ticket_waiting'),
          ('status', 'T', 'closed', '已結案', 4, true, 'ticket_closed'),
          -- 作廢：重複、測試、誤開的單；算結案，不通知客戶。
          ('status', 'T', 'void', '已作廢', 5, true, NULL),
          -- 訂單狀態：做完交付是已結案。
          ('status', 'O', 'closed', '已結案', 1, true, NULL),
          -- 滿意度：結案通知附的評分按鈕，1 到 5 分。
          ('rating', 'T', '1', '1 分', 1, false, NULL),
          ('rating', 'T', '2', '2 分', 2, false, NULL),
          ('rating', 'T', '3', '3 分', 3, false, NULL),
          ('rating', 'T', '4', '4 分', 4, false, NULL),
          ('rating', 'T', '5', '5 分', 5, false, NULL),
          ('severity', 'T', 'blocker', '無法使用', 1, false, NULL),
          ('severity', 'T', 'impaired', '影響作業', 2, false, NULL),
          ('severity', 'T', 'cosmetic', '外觀異常', 3, false, NULL),
          ('severity', 'T', 'question', '諮詢', 4, false, NULL),
          ('project_type', 'T', 'saas', 'SaaS', 1, false, NULL),
          ('project_type', 'T', 'website', '官網／形象網站', 2, false, NULL),
          ('project_type', 'T', 'system', '客製系統', 3, false, NULL),
          ('project_type', 'T', 'consulting', '顧問諮詢', 4, false, NULL),
          ('budget', 'T', 'lt300', 'NT$ 300k 以下', 1, false, NULL),
          ('budget', 'T', '300-800', 'NT$ 300k – 800k', 2, false, NULL),
          ('budget', 'T', '800-2000', 'NT$ 800k – 2M', 3, false, NULL),
          ('budget', 'T', 'gt2000', 'NT$ 2M 以上', 4, false, NULL),
          ('budget', 'T', 'unsure', '還不確定', 5, false, NULL),
          -- 萬用表單：開單是草稿，送出後照流程走，走到沒有去向的節點就結案。running／finished 取自簽核流程走一步時寫的兩種。
          ('status', 'F', 'draft', '草稿', 1, false, NULL),
          ('status', 'F', 'running', '簽核中', 2, false, NULL),
          ('status', 'F', 'finished', '已結案', 3, true, NULL),
          -- 駁回：簽核人不同意，單就結在這裡；算結案。
          ('status', 'F', 'rejected', '已駁回', 4, true, NULL),
          -- HelixStudio 授權申請：與萬用表單同一組狀態，走同一套簽核流程。
          ('status', 'H', 'draft', '草稿', 1, false, NULL),
          ('status', 'H', 'running', '簽核中', 2, false, NULL),
          ('status', 'H', 'finished', '已結案', 3, true, NULL),
          ('status', 'H', 'rejected', '已駁回', 4, true, NULL)
      ) AS o(kind, parent, code, label, sort_order, is_closed, notify_template);
$_$;

COMMENT ON FUNCTION request.fixed_option() IS '寫死的固定選項：服務單、萬用表單與 HelixStudio 授權申請的狀態、嚴重程度、滿意度評分、專案類型、預算範圍。';
