using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Models.Kunigo;

namespace Kunigo.Areas.Saas.Store;

/// <summary>樣品確認的資料存取：讓樣品確認讀 vw_design、寫 design，並拿到放進樣品每一頁的程式</summary>
public class DesignStore(KunigoDbContext service, IWebHostEnvironment site)
{
    #region 專用查詢方法

    /// <summary>單一列：讓樣品確認拿到某一種列裡的一列，含檔案內容</summary>
    public vw_design? QueryDesignItem(string type, string id) =>
        service.vw_designs.FirstOrDefault(row => row.type == type && row.id == id);

    /// <summary>列表：讓樣品確認照條件、排序拿留言和回覆，只拿要用的欄</summary>
    public PageQuery.Found<vw_design> QueryDesignItems(PageQuery.Search search, Expression<Func<vw_design, vw_design>> shape) =>
        PageQuery.Find(service.vw_designs, search, shape);

    /// <summary>樣品頁的程式：讓樣品的每一頁能指出位置、跟上一版比、回報看到哪一頁</summary>
    public string QueryFrameScript()
    {
        using var held = new StreamReader(site.WebRootFileProvider.GetFileInfo("Saas/js/DesignFrame.js").CreateReadStream());

        return held.ReadToEnd();
    }

    #endregion

    #region 基本 CRUD 操作

    /// <summary>寫入樣品確認：新增、修改留言、回覆、確認、看過的紀錄</summary>
    public void InsertDesignList(IReadOnlyList<design> rows)
    {
        service.designs.UpdateRange(rows);
        service.SaveChanges();
    }

    /// <summary>刪除樣品確認的列：把指定的幾列從 design 拿掉</summary>
    public void DeleteDesignList(IReadOnlyList<long> ids)
    {
        ids.ToList().ForEach(id => service.Entry(new design { id = id }).State = EntityState.Deleted);
        service.SaveChanges();
    }

    #endregion
}
