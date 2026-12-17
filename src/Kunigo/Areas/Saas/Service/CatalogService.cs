using Kunigo.Areas.Saas.Logic;

namespace Kunigo.Areas.Saas.Service;

/// <summary>目錄管理：把入口收到的值原樣交給 Logic，結果原樣交回</summary>
public class CatalogService(CatalogLogic logic)
{
    /// <summary>目錄樹</summary>
    public CatalogLogic.Tree LoadTree() => logic.Open();

    /// <summary>選到的那一項的設定</summary>
    /// <param name="id">那一項的編號；空的是第一項</param>
    public CatalogLogic.Item LoadItem(int? id) => logic.Look(id);

    /// <summary>改了一格就存</summary>
    /// <param name="input">那一項和它現在的每一格</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadSaved(CatalogLogic.SaveInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Save(input, actorNo, cancellationToken);

    /// <summary>對目錄樹做一件事：新增、排序、移除</summary>
    /// <param name="input">哪一項、做什麼</param>
    /// <param name="actorNo">誰做的：人員的 AD</param>
    /// <param name="cancellationToken">請求取消</param>
    public Task<PageData.Answer> LoadActed(CatalogLogic.ActInput input, string actorNo, CancellationToken cancellationToken) =>
        logic.Act(input, actorNo, cancellationToken);
}
