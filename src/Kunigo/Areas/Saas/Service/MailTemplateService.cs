using Models.Shared;
using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>信件範本：把信件範本頁送來的值交給 Logic，結果交回給畫面</summary>
public class MailTemplateService(MailTemplateLogic logic)
{
    /// <summary>範本：給畫面每一種信和整封信的樣子</summary>
    public List<vw_message_template> LoadRows(string type) =>
        logic.List(type);

    /// <summary>信的畫面：給畫面一封信組好的樣子</summary>
    public string LoadScreen(message_template letter) =>
        logic.Screen(letter);

    /// <summary>信裡的圖：給畫面一張圖</summary>
    public vw_message_template? LoadImage(string code) =>
        logic.Image(code);

    /// <summary>版本：給畫面一種信和它的整封信存過的每一版</summary>
    public List<vw_message_template> LoadVersions(string code) =>
        logic.Versions(code);

    /// <summary>儲存：把改過的信和樣子交給 Logic</summary>
    public PageData.Answer LoadSaved(IReadOnlyList<message_template> letters, IReadOnlyList<message_template> styles, string who) =>
        logic.Save(letters, styles, who);

    /// <summary>放一張圖：把上傳的檔讀成位元組交給 Logic</summary>
    public async Task<PageData.Answer> LoadPicture(message_template picture, IFormFile file, string who, CancellationToken cancellationToken)
    {
        using var content = new MemoryStream();
        await file.CopyToAsync(content, cancellationToken);

        picture.content = content.ToArray();
        picture.content_type = file.ContentType;

        return logic.Picture(picture, who);
    }

    /// <summary>寄一封給自己：把畫面上現在的樣子交給 Logic</summary>
    public PageData.Answer LoadTested(message_template letter, string who, int accountId) =>
        logic.Test(letter, who, accountId);
}
