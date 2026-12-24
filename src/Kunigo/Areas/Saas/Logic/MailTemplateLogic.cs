using Models.Shared;
using Kunigo.Areas.Saas.Store;

namespace Kunigo.Areas.Saas.Logic;

/// <summary>信件範本：讓架站的人在畫面上設計 Kunigo 寄出的每一封信，不用寫 HTML</summary>
public class MailTemplateLogic(MailTemplateStore store, OrgStore people)
{
    #region 範本

    /// <summary>範本：給畫面每一種信（letter）或兩份整封信的樣子（style）現在用的</summary>
    public List<vw_message_template> List(string type) =>
        store.QueryTemplateItems(
            new PageQuery.Search { terms = [new PageQuery.Term { field = nameof(vw_message_template.type), value = type }], take = 1000 },
            row => new vw_message_template
            {
                code = row.code,
                name = row.name,
                note = row.note,
                position = row.position,
                frame = row.frame,
                needs = row.needs,
                fields = row.fields,
                title = row.title,
                preview = row.preview,
                heading = row.heading,
                blocks = row.blocks,
                style = row.style,
                original = row.original,
            }).rows;

    /// <summary>信的畫面：給畫面這一份內容和樣子組好的一封信，值用範例</summary>
    public string Screen(message_template letter) =>
        string.Concat(store.QueryScreen(letter));

    /// <summary>信裡的圖：給畫面一張圖</summary>
    public vw_message_template? Image(string code) =>
        store.QueryTemplateItem([new PageQuery.Term { field = nameof(vw_message_template.type), value = "image" }, new PageQuery.Term { field = nameof(vw_message_template.code), value = code }]);

    /// <summary>版本：給架站的人一種信和它的整封信存過的每一版，新的在上面</summary>
    public List<vw_message_template> Versions(string code) =>
        store.QueryTemplateItems(new PageQuery.Search
        {
            terms = [new PageQuery.Term { field = nameof(vw_message_template.type), value = "version" }, new PageQuery.Term { field = nameof(vw_message_template.letter_code), value = code }],
            sort = nameof(vw_message_template.id),
            desc = true,
            take = 1000,
        }).rows;

    /// <summary>儲存：讓改過的每一封信和整封信的樣子一次存成新的一版；沒有代碼的是新增一封，回它的代碼給畫面打開</summary>
    public PageData.Answer Save(IReadOnlyList<message_template> letters, IReadOnlyList<message_template> styles, string who)
    {
        letters.ToList().ForEach(one => one.type = "letter");
        styles.ToList().ForEach(one => one.type = "style");
        List<message_template> rows = [.. styles, .. letters];
        rows.ForEach(one => (one.saver_no, one.code) = (who, string.Concat(one.code)));
        store.InsertTemplateList(rows);
        var added = letters.FirstOrDefault(one => one.code == string.Empty) is { } letter
            ? store.QueryTemplateItem([new PageQuery.Term { field = nameof(vw_message_template.type), value = "letter" }, new PageQuery.Term { field = nameof(vw_message_template.id), value = letter.id.ToString() }])
            : null;

        return PageData.Answer.Success(added == null ? "已儲存" : "已新增", added?.code, added?.name);
    }

    /// <summary>放一張圖：把圖存好，讓信裡用它的名字放得進去</summary>
    public PageData.Answer Picture(message_template picture, string who)
    {
        var code = Guid.NewGuid().ToString("N");
        picture.type = "image";
        picture.code = code;
        picture.saver_no = who;
        store.InsertTemplateList([picture]);

        return PageData.Answer.Success("", code);
    }

    /// <summary>寄一封給自己：讓畫面上現在的樣子寄到寫的人的本人信箱</summary>
    public PageData.Answer Test(message_template letter, string who, int accountId)
    {
        letter.type = "test";
        letter.saver_no = who;
        store.InsertTemplateList([letter]);

        return PageData.Answer.Success("正在寄到 " + people.QueryPrincipalItem("user", accountId)?.forward_to);
    }

    #endregion
}
