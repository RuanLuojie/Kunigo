-- 一開始的 Cloudflare 機器（https://www.cloudflare.com/ips/）：建好就認得出從 Cloudflare 來的訪客；再跑一次時換成這一版的
DELETE FROM ip_range.ip_range WHERE type = 'cloudflare';

INSERT INTO ip_range.ip_range (type, first_ip, last_ip, source)
SELECT 'cloudflare', host(network(n.net))::inet, host(broadcast(n.net))::inet, 'cloudflare-ips-2026-12'
  FROM (VALUES ('173.245.48.0/20'::inet),
               ('103.21.244.0/22'::inet),
               ('103.22.200.0/22'::inet),
               ('103.31.4.0/22'::inet),
               ('141.101.64.0/18'::inet),
               ('108.162.192.0/18'::inet),
               ('190.93.240.0/20'::inet),
               ('188.114.96.0/20'::inet),
               ('197.234.240.0/22'::inet),
               ('198.41.128.0/17'::inet),
               ('162.158.0.0/15'::inet),
               ('104.16.0.0/13'::inet),
               ('104.24.0.0/14'::inet),
               ('172.64.0.0/13'::inet),
               ('131.0.72.0/22'::inet),
               ('2400:cb00::/32'::inet),
               ('2606:4700::/32'::inet),
               ('2803:f800::/32'::inet),
               ('2405:b500::/32'::inet),
               ('2405:8100::/32'::inet),
               ('2a06:98c0::/29'::inet),
               ('2c0f:f248::/32'::inet)) AS n(net);

INSERT INTO ip_range.ip_range (type, source)
SELECT 'batch', 'cloudflare-ips-2026-12'
 WHERE NOT EXISTS (SELECT 1 FROM ip_range.ip_range AS r WHERE r.type = 'batch' AND r.source = 'cloudflare-ips-2026-12');

-- 一開始的雲端機房：每一個編號的登記都在 https://stat.ripe.net/AS<編號>；之後由管理員在監控台的「防火牆」新增、移除；再跑一次只補這一版新多的，移除過的不補回來
INSERT INTO ip_range.ip_range (type, name, asn, source)
SELECT v.*
  FROM (VALUES
	('cloud', 'AWS', 16509, 'cloud'),
	('cloud', 'AWS', 14618, 'cloud'),
	('cloud', 'Google Cloud', 396982, 'cloud'),
	('cloud', 'Microsoft Azure', 8075, 'cloud'),
	('cloud', 'DigitalOcean', 14061, 'cloud'),
	('cloud', 'Hetzner', 24940, 'cloud'),
	('cloud', 'Hetzner Cloud', 213230, 'cloud'),
	('cloud', 'Hetzner Cloud', 212317, 'cloud'),
	('cloud', 'OVHcloud', 16276, 'cloud'),
	('cloud', 'Fly.io', 40509, 'cloud'),
	('cloud', 'Railway', 400940, 'cloud'),
	('cloud', 'Akamai（Linode）', 63949, 'cloud'),
	('cloud', 'Vultr', 20473, 'cloud'),
	('cloud', 'Oracle Cloud', 31898, 'cloud'),
	('cloud', '阿里雲', 45102, 'cloud'),
	('cloud', '騰訊雲', 132203, 'cloud'),
	('cloud', 'Contabo', 51167, 'cloud'),
	('cloud', 'Scaleway', 12876, 'cloud'),
	('cloud', 'FranTech', 53667, 'cloud'),
	('cloud', 'M247', 9009, 'cloud'),
	('cloud', 'Datacamp', 60068, 'cloud'),
	('cloud', 'Datacamp', 212238, 'cloud'),
	('cloud', 'Leaseweb', 60781, 'cloud'),
	('cloud', 'Leaseweb', 28753, 'cloud'),
	('cloud', 'ColoCrossing', 36352, 'cloud')) AS v(type, name, asn, source)
 WHERE update.offer('cloud', v.asn::text)
   AND NOT EXISTS (SELECT 1 FROM ip_range.ip_range AS r WHERE r.type = 'cloud' AND r.asn = v.asn);
