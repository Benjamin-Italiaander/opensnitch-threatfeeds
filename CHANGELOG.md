# Changelog

## 1.2.0 — 2026-12-06

### Added
- **Popular-domain safety net**: the exact top 1,000 domains of the Tranco
  ranking are never blocked (`popular_protect`, 0 = off), refreshed
  weekly. Subdomains are not protected, so phishing on popular hosting
  platforms stays blocked. Each run logs the listed domains it kept reachable.
- `vk.com` and `vkontakte.ru` added to the protected core services
  (Phishing Army listed `vkontakte.ru`).

## 1.1.0 — 2026-12-06

### Added
- **Domain blocking**: rule `001-threatfeed-block-domains` (OpenSnitch
  `lists.domains`, blocks the DNS lookup itself). Domain feeds: ThreatFox,
  URLhaus, Hagezi TIF mini + medium, OpenPhish, Phishing Army, C2IntelFeeds,
  stalkerware indicators, malware-filter phishing, Scam Blocklist, NoCoin,
  Phishunt; optional CERT Polska, Phishing.Database, ShadowWhisperer,
  Dandelion Sprout. Core services are never blocked; on user-content
  platforms only single tenants. `exclude_domains` for your own exceptions.
- `check`, `allow`, `block`, `remove` and the popup accept domains.
- IP feeds: URLhaus, FireHOL level 1/2, Team Cymru bogons, AbuseIPDB,
  AlienVault OTX, GreyNoise, Hagezi TIF IPs, IPsum level 3, Binary Defense,
  C2IntelFeeds, Botvrij; optional Threatview, Tor exits, BruteForceBlocker,
  DataPlane SSH, SSLBL.
- **Merged lists**: one deduplicated list per type in `merged/`, plus plain
  `merged/blocklist.txt` and `merged/domainlist.txt`. `list_mode` chooses
  between `merged` (default, less memory) and `per-feed`. New `merge` command
  and `install.sh --list-mode`.
- **Download-limit backoff**: after HTTP 429 a URL is not requested again
  until the limit resets (`[wait]` in the log, not counted as a failure).
- **Stale warning**: `[STALE]` in the log and `STALE` in `status` when a feed
  has had no successful download for `stale_hours` (default 48).
- `check-feeds` command and a weekly GitHub Actions job that opens an issue
  when a feed breaks.

### Changed
- ThreatFox: full export once a day, recent export merged in between, no
  retries (abuse.ch download quota).
- Block rules changed to *allow* by the OpenSnitch UI editor are restored to
  *deny* on every update.

### Fixed
- The popup never offers rules for local/private IPs (a blocked DNS lookup
  shows up as a connection to the local resolver `127.0.0.53`).

## 1.0.0 — 2026-12-06

- First release: Spamhaus DROP, ThreatFox, Feodo Tracker, Emerging Threats,
  DShield, CINS Army as OpenSnitch `lists.ips` / `lists.nets` deny rules,
  systemd timer, desktop Block/Allow popup.
