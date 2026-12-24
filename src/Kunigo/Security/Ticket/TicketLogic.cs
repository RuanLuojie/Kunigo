using System.ComponentModel.DataAnnotations;

namespace Kunigo.Security.Ticket;

/// <summary>認人邏輯：用這台瀏覽器的票認出是哪一位</summary>
public class TicketLogic(AccessStore store)
{
    #region 認人

    /// <summary>認人：找出這台瀏覽器拿著、還算數的那一張票</summary>
    public Signed? Recognized() =>
        store.QueryItems("signed", null)
            .Select(row => new Signed
            {
                account_id = row.account_id!.Value,
                employee_no = row.employee_no!,
                name = string.Concat(row.name),
                email = string.Concat(row.email),
                code = row.code!,
                title = string.Concat(row.title),
            })
            .FirstOrDefault();

    #endregion

    #region 模型

    /// <summary>認出的人：這台瀏覽器的票對到的那一位</summary>
    public class Signed
    {
        /// <summary>帳號編號：principal.id</summary>
        public int account_id { get; set; }

        /// <summary>人員 AD：人員編號</summary>
        [StringLength(40)]
        public string employee_no { get; set; } = string.Empty;

        /// <summary>姓名：認出來的人叫什麼</summary>
        public string name { get; set; } = string.Empty;

        /// <summary>信箱：登入用的公司信箱</summary>
        [StringLength(255)]
        public string email { get; set; } = string.Empty;

        /// <summary>票編號：這次登入的編號</summary>
        [StringLength(64)]
        public string code { get; set; } = string.Empty;

        /// <summary>裝置名稱：這次登入用的裝置，寫在紀錄上</summary>
        public string title { get; set; } = string.Empty;
    }

    #endregion
}
