-- 範本的紀錄：誰存了哪一封、改了什麼
CREATE OR REPLACE FUNCTION message_template.log_template() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    old message_template.message_template%ROWTYPE;
BEGIN
    SELECT * INTO old FROM message_template.message_template AS t WHERE t.type = NEW.type AND t.code = NEW.code AND t.id < NEW.id ORDER BY t.id DESC LIMIT 1;
    PERFORM event_log.log_change('template', NEW.type || '-' || NEW.code,
        CASE NEW.type WHEN 'letter' THEN (SELECT d.name FROM message_template.message_template AS d WHERE d.type = 'letter' AND d.code = NEW.code AND d.is_default) ELSE CASE NEW.code WHEN 'common' THEN '整封信' ELSE '歡迎信的整封信' END END,
        CASE WHEN NEW.is_default THEN 'create' ELSE 'update' END,
        CASE
            WHEN NEW.is_default THEN '[]'::jsonb
            WHEN NEW.type = 'letter' THEN jsonb_build_array(
                jsonb_build_object('name', '主旨', 'from', old.title, 'to', NEW.title),
                jsonb_build_object('name', '預覽文字', 'from', old.preview, 'to', NEW.preview),
                jsonb_build_object('name', '標題', 'from', old.heading, 'to', NEW.heading),
                jsonb_build_object('name', '內容', 'from', CASE WHEN old.blocks <> NEW.blocks THEN '第 ' || old.id || ' 版' ELSE '' END, 'to', CASE WHEN old.blocks <> NEW.blocks THEN '第 ' || NEW.id || ' 版' ELSE '' END))
            ELSE (SELECT jsonb_agg(jsonb_build_object('name', n.name,
                                                      'from', CASE WHEN n.key IN ('logo', 'picture', 'footer') THEN CASE WHEN old.style -> n.key IS DISTINCT FROM NEW.style -> n.key THEN '之前的' ELSE '' END ELSE old.style ->> n.key END,
                                                      'to', CASE WHEN n.key IN ('logo', 'picture', 'footer') THEN CASE WHEN old.style -> n.key IS DISTINCT FROM NEW.style -> n.key THEN '換了' ELSE '' END ELSE NEW.style ->> n.key END))
                    FROM (VALUES ('logo', '標誌'), ('picture', '左邊的圖'), ('header', '頂端的顏色'), ('background', '背景的顏色'), ('paper', '信紙的顏色'), ('panel', '面板的顏色'), ('text', '文字的顏色'), ('size', '文字的大小'),
                                 ('link', '連結的顏色'), ('button', '按鈕的顏色'), ('radius', '按鈕的圓角'), ('product', '站台稱呼'), ('footer', '頁尾')) AS n(key, name)
                   WHERE NEW.style ? n.key OR old.style ? n.key) END);
    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION message_template.log_template() IS '登入的人新增一封信，或儲存一種信、一份樣子時記一筆紀錄，儲存的寫主旨、預覽文字、標題、內容，或每一個顏色和設定各從什麼改成什麼。';
