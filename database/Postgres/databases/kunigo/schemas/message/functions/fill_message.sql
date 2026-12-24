-- 訊息的規則：寫進一列之前補齊對話、檔案大小、轉發的內容，寫不進去的每一個原因一次說完
CREATE OR REPLACE FUNCTION message.fill_message() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    target record;
    source record;
    room record;
BEGIN
    IF NEW.type IN ('text', 'edit') THEN
        NEW.text := btrim(replace(NEW.text, E'\r\n', E'\n'), E' \t\n');
    END IF;

    IF NEW.type IN ('edit', 'delete', 'pin', 'unpin') THEN
        SELECT m.type, m.room_id, m.member_ids, m.account_id,
               COALESCE((SELECT x.type = 'pin' FROM message.message AS x WHERE x.message_id = m.id AND x.type IN ('pin', 'unpin') ORDER BY x.id DESC LIMIT 1), false) AS pinned
          INTO target
          FROM message.message AS m
         WHERE m.id = NEW.message_id AND m.type IN ('text', 'photo', 'file', 'card') AND NEW.account_id = ANY (m.member_ids)
           AND NOT EXISTS (SELECT 1 FROM message.message AS d WHERE d.message_id = m.id AND d.type = 'delete');

        PERFORM public.refuse(
            CASE WHEN target.type IS NULL THEN '找不到這一則訊息，可能已經刪了' END,
            CASE WHEN NEW.type = 'edit' AND target.account_id <> NEW.account_id THEN '只能修改自己傳的訊息' END,
            CASE WHEN NEW.type = 'delete' AND target.account_id <> NEW.account_id THEN '只能刪除自己傳的訊息' END,
            CASE WHEN NEW.type = 'edit' AND target.type <> 'text' THEN '圖片、文件、帳密不能修改' END,
            CASE WHEN NEW.type = 'edit' AND COALESCE(NEW.text, '') = '' THEN '要打字' END,
            CASE WHEN NEW.type = 'edit' AND length(NEW.text) > 4000 THEN '訊息最多 4,000 個字' END,
            CASE WHEN NEW.type = 'pin' AND target.pinned THEN '這一則已經釘選了' END,
            CASE WHEN NEW.type = 'unpin' AND NOT target.pinned THEN '這一則沒有釘選' END);

        NEW.room_id := target.room_id;
        NEW.member_ids := target.member_ids;
        RETURN NEW;
    END IF;

    IF NEW.type = 'group' THEN
        NEW.name := btrim(COALESCE(NEW.name, ''));
        NEW.member_ids := ARRAY(SELECT k.uid FROM unnest(NEW.account_id || NEW.member_ids) WITH ORDINALITY AS k(uid, at) GROUP BY k.uid ORDER BY min(k.at));

        PERFORM public.refuse(
            CASE WHEN cardinality(NEW.member_ids) < 3 THEN '群組要選兩個人以上' END,
            CASE WHEN cardinality(NEW.member_ids) > message.most_members() THEN format('群組最多 %s 個人（自己算一個）', message.most_members()) END,
            CASE WHEN length(NEW.name) > 30 THEN '群組名稱最多 30 個字' END,
            CASE WHEN EXISTS (SELECT 1 FROM unnest(NEW.member_ids) AS k(uid)
                               WHERE NOT EXISTS (SELECT 1 FROM principal.vw_principal AS p WHERE (p.type)::text = 'user' AND p.id = k.uid AND p.state = 'ready')) THEN '勾的人裡有找不到的同事' END);
        RETURN NEW;
    END IF;

    SELECT r.room_key, r.member_ids, r.closed_text INTO room
      FROM message.vw_message AS r
     WHERE r.type = 'room' AND (r.group_id = NEW.room_id OR (NEW.room_id IS NULL AND r.group_id IS NULL AND r.member_ids = NEW.member_ids));

    IF NEW.type = 'forward' THEN
        SELECT v.type, v.text, v.title, v.content, v.content_type, v.width, v.height, v.secret INTO source
          FROM message.vw_message AS v
         WHERE v.id = NEW.source_id AND v.type <> 'room';

        PERFORM public.refuse(
            CASE WHEN source.type IS NULL THEN '找不到這一則訊息，可能已經刪了' END,
            CASE WHEN room.room_key IS NULL THEN '找不到要轉發的對話' END,
            NULLIF(room.closed_text, ''));

        NEW.type := source.type;
        NEW.text := source.text;
        NEW.name := source.title;
        NEW.content := source.content;
        NEW.content_type := source.content_type;
        NEW.width := source.width;
        NEW.height := source.height;
        NEW.secret_plain := source.secret;
    END IF;

    IF NEW.type = 'card' THEN
        NEW.text := COALESCE(NEW.text, '');
        NEW.secret_plain := COALESCE(NEW.secret_plain, '');
    END IF;

    PERFORM public.refuse(
        CASE WHEN room.room_key IS NULL THEN '找不到這個對話' END,
        NULLIF(room.closed_text, ''),
        CASE WHEN NEW.type = 'text' AND COALESCE(NEW.text, '') = '' THEN '要打字' END,
        CASE WHEN NEW.type = 'text' AND length(NEW.text) > 4000 THEN '訊息最多 4,000 個字' END,
        CASE WHEN NEW.type = 'card' AND btrim(COALESCE(NEW.name, '')) = '' THEN '這一組沒有名稱' END,
        CASE WHEN NEW.type = 'card' AND length(NEW.text) > 500 THEN '帳號最多 500 個字' END,
        CASE WHEN NEW.type = 'card' AND length(NEW.secret_plain) > 1000 THEN '密碼最多 1,000 個字' END,
        CASE WHEN NEW.type IN ('photo', 'file') AND COALESCE(octet_length(NEW.content), 0) = 0 THEN format('「%s」是空的檔', NEW.name) END,
        CASE WHEN NEW.type IN ('photo', 'file') AND octet_length(NEW.content) > 20971520 THEN format('「%s」超過 20 MB', NEW.name) END);

    IF NEW.type IN ('photo', 'file') THEN
        NEW.size := octet_length(NEW.content);
        NEW.content_type := COALESCE(NULLIF(NEW.content_type, ''), 'application/octet-stream');
        NEW.type := CASE WHEN NEW.content_type ILIKE 'image/%' AND NEW.width > 0 AND NEW.height > 0 THEN 'photo' ELSE 'file' END;
    END IF;

    NEW.member_ids := room.member_ids;
    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION message.fill_message() IS '寫進 message 的一列之前（觸發器 message_fill）：edit、delete、pin、unpin 照那一則填群組和看得到的人；group 自己排第一個、同一個人只算一次；傳到對話的照對話填看得到的人；forward 照抄 source_id 那一則（種類也換成那一則的）；檔案算出大小、是不是圖片（種類是 image/ 而且有寬高）。寫不進去的每一個原因用「；」接起來擋下。';
