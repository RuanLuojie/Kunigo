// 收信程式（Cloudflare Email Worker，名字 kunigo-mail）：寄到公司信箱的每一封信，原樣存一份等 Kunigo.EdgeJob 來拿，同時整封轉到這個公司信箱的本人信箱
//   MAIL：綁上的 Workers KV（名字 kunigo-mail）
//     forward/<公司信箱>          這個公司信箱的本人信箱（Kunigo.EdgeJob 寫的）
//     mail/<公司信箱>/<信的代號>   存下來的一封信，原樣；附帶寄件信箱（from）和收到的時刻（at，毫秒）
//   信的代號：Message-ID 的 SHA-256；寄件伺服器把同一封信再送一次，蓋在同一個鍵上
//   存和轉寄各做各的，一邊沒做成另一邊照做；兩邊都沒做成才退信，寄件人才知道這封信沒有到
export default {
    async email(message, env) {
        const to = message.to.toLowerCase();
        const raw = await new Response(message.raw).arrayBuffer();
        const name = message.headers.get('message-id') || crypto.randomUUID();
        const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(name));
        const code = [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, '0')).join('');

        const done = await Promise.allSettled([
            env.MAIL.put(`mail/${to}/${code}`, raw, { metadata: { from: message.from, at: Date.now() } }),
            env.MAIL.get(`forward/${to}`).then((address) => (address ? message.forward(address) : Promise.reject(new Error(`no forward address for ${to}`)))),
        ]);

        done.filter((one) => one.status === 'rejected').forEach((one) => console.error(one.reason));
        if (done.every((one) => one.status === 'rejected')) {
            message.setReject('Mailbox unavailable');
        }
    },
};
