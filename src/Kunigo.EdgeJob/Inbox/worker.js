// 收信程式：讓寄到公司信箱的信存一份等 Kunigo.EdgeJob 拿進 WebMail，同時轉到本人信箱
export default {
    // 收一封信：存一份給 WebMail、轉一份給本人信箱，兩邊都沒做成才退信讓寄件人知道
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
