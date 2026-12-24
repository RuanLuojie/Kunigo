-- 預設 Cloudflare 連線：連去哪裡、同意後先回到哪一頁、這一版要哪些權限；管理員在監控台按「連接」之後才開始用；再跑一次換成這一版的，連接的帳號、停用不動
INSERT INTO connection.connection (type, name, url, auth_url, relay_url, scope)
VALUES ('cloudflare', 'Cloudflare', 'https://api.cloudflare.com/client/v4', 'https://dash.cloudflare.com/oauth2', 'https://kunigo.ruanlj.com/',
        'account-settings.read account-rule-lists.write email-routing-address.write workers-scripts.edit workers-kv-storage.write zone.read zone-waf.write zone-transform-rules.write email-routing-rule.write offline_access')
ON CONFLICT (type) WHERE type NOT IN ('grant', 'start', 'result') DO UPDATE SET (name, url, auth_url, relay_url, scope) = (EXCLUDED.name, EXCLUDED.url, EXCLUDED.auth_url, EXCLUDED.relay_url, EXCLUDED.scope);
