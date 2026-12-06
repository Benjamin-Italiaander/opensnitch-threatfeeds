# opensnitch-threatfeeds

Automatically block connections to IP addresses **and domains** that appear on
public threat lists, using the [OpenSnitch](https://github.com/evilsocket/opensnitch)
application firewall. Built for **headless Linux servers** (install, forget, it
keeps blocking), with an optional **Block / Allow popup** for desktops.

| Feed | What it lists | Default | Key |
|---|---|---|---|
| [Spamhaus DROP](https://www.spamhaus.org/blocklists/do-not-route-or-peer/) (IPv4 + IPv6) | criminally controlled networks | on | – |
| [abuse.ch ThreatFox](https://threatfox.abuse.ch/) | malware IOCs and C2 servers | on | [abuse.ch](https://auth.abuse.ch/) |
| [abuse.ch URLhaus](https://urlhaus.abuse.ch/) | hosts serving malware right now (only URLs with an IP address as host) | on | [abuse.ch](https://auth.abuse.ch/) |
| [abuse.ch Feodo Tracker](https://feodotracker.abuse.ch/) | botnet C2 servers | on | – |
| [Emerging Threats](https://rules.emergingthreats.net/blockrules/) | known compromised hosts | on | – |
| [FireHOL level 1](https://iplists.firehol.org/?ipset=firehol_level1) | aggregated lists, minimum false positives | on | – |
| [Team Cymru full bogons](https://www.team-cymru.org/bogon-reference.html) IPv4 | unallocated address space | on | – |
| [AbuseIPDB](https://www.abuseipdb.com/) | community-reported abusive IPs (confidence ≥ 90) | on | [free key](https://www.abuseipdb.com/account/api) |
| [AlienVault OTX](https://otx.alienvault.com/) | IPs from your subscribed pulses (last 30 days) | on | [free key](https://otx.alienvault.com/settings) |
| [GreyNoise Block](https://viz.greynoise.io/) | internet scanners, from your own GreyNoise block list | on | your list URL |
| [DShield block list](https://feeds.dshield.org/block.txt) | top attacking /24s (mostly inbound scanners) | off | – |
| [CINS Army](https://cinsscore.com/) | poor-reputation IPs (mostly inbound attackers) | off | – |
| [blocklist.de](https://www.blocklist.de/) | brute force and attacks on SSH/mail/web | off | – |
| [FireHOL level 2](https://iplists.firehol.org/?ipset=firehol_level2) | attacks seen in the last 48 hours | off | – |
| Team Cymru full bogons IPv6 | unallocated IPv6 space (~160,000 entries) | off | – |
| [Hagezi TIF IPs](https://github.com/hagezi/dns-blocklists#tif) | IPs from the Hagezi threat intelligence feeds (~35k) | on | – |
| [IPsum level 3](https://github.com/stamparm/ipsum) | IPs on 3 or more public blacklists (~17k) | on | – |
| [Binary Defense](https://www.binarydefense.com/banlist.txt) | Artillery threat intelligence ban list | on | – |
| [C2IntelFeeds](https://github.com/drb-ra/C2IntelFeeds) IPs | Cobalt Strike and other C2 servers, last 30 days | on | – |
| [Botvrij.eu](https://www.botvrij.eu/) | malicious destination IPs from MISP | on | – |
| [Threatview.io](https://threatview.io/) | high-confidence malicious IPs | off | – |
| [Tor exit nodes](https://check.torproject.org/torbulkexitlist) | policy choice: block traffic to/from Tor exits | off | – |
| [BruteForceBlocker](https://danger.rulez.sk/index.php/bruteforceblocker/) | SSH brute-force attackers (mostly inbound) | off | – |
| [DataPlane.org](https://dataplane.org/) SSH | SSH password-auth attackers, last 7 days (mostly inbound) | off | – |
| [abuse.ch SSLBL](https://sslbl.abuse.ch/) | malicious TLS infrastructure: **retired, currently empty** | off | – |

**Domain feeds** (rule `001-threatfeed-block-domains`):

| Domain feed | What it lists | Default | Key |
|---|---|---|---|
| ThreatFox domains | malware / C2 domains | on | [abuse.ch](https://auth.abuse.ch/) |
| URLhaus domains | malware download domains | on | [abuse.ch](https://auth.abuse.ch/) |
| [Hagezi TIF mini](https://github.com/hagezi/dns-blocklists#tif) | threat intelligence feeds: malware, phishing, C2, scam (~135k) | on | – |
| [OpenPhish](https://openphish.com/) | active phishing sites | on | – |
| Hagezi TIF medium | larger version (~400k) | on | – |
| [Phishing Army](https://phishing.army/) | phishing domains (~150k) | on | – |
| [C2IntelFeeds](https://github.com/drb-ra/C2IntelFeeds) domains | C2 domains, last 30 days, abused platforms filtered | on | – |
| [CERT Polska](https://cert.pl/en/warning-list/) | phishing and scam domains (~130k, mostly already in Phishing Army) | off | – |
| [Phishing.Database](https://github.com/mitchellkrogza/Phishing.Database) | active phishing domains (~390k, more false positives) | off | – |
| [Stalkerware indicators](https://github.com/AssoEchap/stalkerware-indicators) | stalkerware / spyware apps phoning home | on | – |
| [malware-filter phishing](https://gitlab.com/malware-filter/phishing-filter) | phishing domains from PhishTank, OpenPhish and PhishStats (~16k) | on | – |
| [Scam Blocklist](https://github.com/durablenapkin/scamblocklist) | fake shops and scam sites | on | – |
| [NoCoin](https://github.com/hoshsadiq/adblock-nocoin-list) | cryptojacking / browser mining | on | – |
| [Phishunt.io](https://phishunt.io/) | fresh phishing sites | on | – |
| [ShadowWhisperer Malware](https://github.com/ShadowWhisperer/BlockLists) | malware domains (~30k) | off | – |
| [Dandelion Sprout Anti-Malware](https://github.com/DandelionSprout/adfilt) | malware and scam domains (~12k) | off | – |

A feed whose key is not set is skipped automatically. Notes:
* **Private ranges are always removed.** FireHOL and the bogon lists contain
  private ranges (10/8, 192.168/16, 100.64/10 used by Tailscale, ...). They
  are always dropped, so your LAN, VPN and Docker networks are never blocked.
* **URLhaus** lists malware URLs. Only those whose host is an IP address are
  used. Domains like GitHub or Google Drive are shared by many people and are
  never resolved and blocked.
* **Domains are blocked at the DNS lookup.** OpenSnitch sees the DNS query
  for a listed name and denies it, so the name never resolves. It matches the
  **exact** host name: `evil.example` does not cover `www.evil.example`.
* **Core services are never blocked by domain:** GitHub, Google, Microsoft,
  Apple, Cloudflare, Ubuntu/Canonical, Debian, PyPI, Flathub, … and all their
  subdomains. On user-content platforms (`pages.dev`, `github.io`,
  `workers.dev`, Google Cloud Storage buckets, …) a single malicious site is
  blocked, never the platform. Add your own with `exclude_domains`.
* **Popular-domain safety net.** The exact top 1,000 domains of the
  [Tranco ranking](https://tranco-list.eu/) are never blocked, in case a feed
  lists one by mistake (`popular_protect`, 0 = off; refreshed weekly). Only
  the exact name and `www.` are protected: `evil.weebly.com` stays blocked.
  Every run logs which listed domains it kept reachable (`[popular] …`).
  Keep the number small: popular is not the same as safe. The top 10,000
  includes botnet C2 domains, crypto miners and stalkerware, which rank high
  because infected devices query them constantly.
* **GreyNoise** has no free bulk download through its API. Create a block list
  in GreyNoise (free tier available) and set its personal URL as
  `greynoise_block_url`.
* **Download limits are respected:**
  * AbuseIPDB: at most every 5.5 hours; the free tier allows 5 a day.
  * URLhaus and OTX: every 12 hours.
  * ThreatFox: see [below](#threatfox-download-quota).

You can add your own feeds too (see [Configuration](#configuration)).

## How it works

```
 systemd timer (every 6 h)
        │
        ▼
 opensnitch-threatfeeds update ──► /etc/opensnitchd/threatfeeds/ips/*.txt   (single IPs)
   downloads + cleans the feeds    /etc/opensnitchd/threatfeeds/nets/*.txt  (CIDR ranges)
                                   /etc/opensnitchd/threatfeeds/domains/*.txt (host names)
                                          │  OpenSnitch reloads changed lists automatically
                                          ▼
 opensnitchd rules  001-threatfeed-block-ips      deny  dest IP in lists.ips
                    001-threatfeed-block-nets     deny  dest IP in lists.nets
                    001-threatfeed-block-domains  deny  dest host in lists.domains
                    000-threatfeed-allow-*        your exceptions (checked first)
```

* Every **outgoing** connection from any program to a listed IP or domain is
  dropped before it is made.
* Private, loopback, link-local, multicast and reserved addresses are never
  blocked, and neither is anything in your `exclude` list.
* If a download fails, the previous list stays active.
* Everything else keeps working: on a headless server, OpenSnitch's
  `DefaultAction` (normally `allow`) applies to all other traffic.

## Merged list (duplicates removed)

Many feeds overlap: on a test machine the feeds held 98,386 IP/network entries
and 726,269 domains, but only 61,306 and 518,805 after removing duplicates.
Every update therefore also builds one merged list in
`/etc/opensnitchd/threatfeeds/merged/`:

| File | Contents |
|---|---|
| `merged/ips/all.txt`, `merged/nets/all.txt`, `merged/domains/all.txt` | what OpenSnitch loads in `merged` mode |
| `merged/blocklist.txt` | all IPs and networks of all feeds, one per line, deduplicated |
| `merged/domainlist.txt` | all domains of all feeds, one per line, deduplicated |

When merging, duplicates are removed, single IPs inside a listed network are
dropped, and overlapping or adjacent networks are combined.

**Choose what OpenSnitch loads** with `list_mode` in the config (or
`install.sh --list-mode`):

* `"merged"` (default): one deduplicated list per type. Uses less memory
  (207 → 147 MB with all default feeds on the test machine).
* `"per-feed"`: every feed's list file is loaded separately, as in earlier
  versions.

Which feeds go into the merged list is set as usual with `feeds` /
`domain_feeds`. The per-feed files stay in place either way, so `check`,
`status` and the popup still show which feed listed an address.
`sudo opensnitch-threatfeeds merge` rebuilds the merged list without
downloading anything.

## Install

Requirements: Linux with systemd and Python 3.8+. The installer installs
OpenSnitch ≥ 1.5 itself if it is missing (apt / dnf / zypper / pacman, falling
back to the official GitHub release package).

```bash
git clone https://github.com/Benjamin-Italiaander/opensnitch-threatfeeds.git
cd opensnitch-threatfeeds
sudo ./install.sh
```

> This repository uses git's **SHA-256** object format, so cloning needs a
> recent git (2.42+ recommended). On servers with an older git (e.g. Ubuntu
> 20.04, Debian 10/11, RHEL 8), download the tarball instead:
>
> ```bash
> # a fixed release (see CHANGELOG.md):
> curl -fsSL https://github.com/Benjamin-Italiaander/opensnitch-threatfeeds/archive/refs/tags/v1.2.0.tar.gz | tar xz
> cd opensnitch-threatfeeds-1.2.0 && sudo ./install.sh
> # or the latest code:
> curl -fsSL https://github.com/Benjamin-Italiaander/opensnitch-threatfeeds/archive/refs/heads/main.tar.gz | tar xz
> cd opensnitch-threatfeeds-main && sudo ./install.sh
> ```
>
> To upgrade, download the tarball again and re-run `install.sh`.
> `opensnitch-threatfeeds --version` shows the installed version.

### With ThreatFox (recommended)

abuse.ch requires a free Auth-Key for ThreatFox downloads. Get one at
<https://auth.abuse.ch/> and pass it **without** putting it on the command line:

```bash
echo 'YOUR-KEY' > ~/abusech.key && chmod 600 ~/abusech.key
sudo ./install.sh --key-file ~/abusech.key && rm ~/abusech.key
# or: ABUSECH_AUTH_KEY='YOUR-KEY' sudo -E ./install.sh
```

The key is stored in `/etc/opensnitch-threatfeeds/config.json` (mode 600, root
only). It is never written to the repository.

### Many servers at once

```bash
for h in web1 web2 db1; do
  scp ~/abusech.key "$h":/tmp/abusech.key
  ssh -t "$h" 'git clone https://github.com/Benjamin-Italiaander/opensnitch-threatfeeds.git /opt/opensnitch-threatfeeds 2>/dev/null \
      || git -C /opt/opensnitch-threatfeeds pull; \
      sudo /opt/opensnitch-threatfeeds/install.sh --key-file /tmp/abusech.key; rm -f /tmp/abusech.key'
done
```

### Upgrade

```bash
cd opensnitch-threatfeeds && git pull && sudo ./install.sh
```

Re-running the installer keeps your config, key and exceptions.

### Installer options

| Option | Meaning |
|---|---|
| `--key-file FILE` / `--key KEY` | abuse.ch Auth-Key (or env `ABUSECH_AUTH_KEY`) |
| `--abuseipdb-key-file FILE` | AbuseIPDB API key (or env `ABUSEIPDB_API_KEY`) |
| `--otx-key-file FILE` | AlienVault OTX API key (or env `OTX_API_KEY`) |
| `--greynoise-url-file FILE` | your GreyNoise Block list URL (or env `GREYNOISE_BLOCK_URL`) |
| `--enable FEED` / `--disable FEED` | toggle feeds, e.g. `--enable dshield` (repeatable) |
| `--list-mode merged\|per-feed` | load the merged, deduplicated list (default) or every feed list separately |
| `--desktop USER` | also install the Block/Allow popup for a desktop user |
| `--no-opensnitch-install` | fail instead of installing OpenSnitch |
| `--no-update` | don't download the feeds now; the timer will do it |

### ThreatFox download quota

abuse.ch lets each export file be downloaded about **4 times its size per day**
(partial and cancelled downloads count too), and the limit resets at 00:00 UTC.
The tool therefore:
* fetches the **full** export at most once every 24 hours;
* merges the small **recent** export in between, at most every ~6 hours;
* never retries ThreatFox downloads;
* keeps the last good copy when a download is refused (HTTP 429);
* after a refusal, does not request that file again until the limit resets
  (00:00 UTC for abuse.ch; for other sources the server's `Retry-After`, or
  6 hours). This applies to every feed. The log shows `[wait]`, and it does
  not count as a failure.

The quota may apply per Auth-Key. If many machines share one key, they compete
for the same 4 downloads a day. For more than about 3 machines, give each its
own key (free at <https://auth.abuse.ch/>).

## Keeping the feeds healthy

Feeds die, move or change format without notice. Two things catch that:

* **Stale warning.** If a feed has had no successful download for
  `stale_hours` (default 48), every run logs `[STALE] <feed>: last successful
  download … ago` and `status` marks the feed `STALE`. Usually the URL
  changed or a key expired.
* **Weekly check on GitHub.** `.github/workflows/feed-health.yml` runs
  `opensnitch-threatfeeds check-feeds` every Monday. It downloads every feed that
  needs no key and opens an issue (or comments on the open one) when a feed is
  broken. Run it yourself any time:

  ```bash
  opensnitch-threatfeeds check-feeds     # exit code 1 = a feed is broken
  ```

## Usage

```bash
opensnitch-threatfeeds status                # feeds, counts, last download (STALE), rules, timer
sudo opensnitch-threatfeeds update           # refresh now
sudo opensnitch-threatfeeds merge            # rebuild the merged list only
opensnitch-threatfeeds check 1.2.3.4         # which feed lists this IP? (exit code 3 = listed)
opensnitch-threatfeeds check evil.example    # ... or this domain
sudo opensnitch-threatfeeds allow 1.2.3.4                          # exception for all programs
sudo opensnitch-threatfeeds allow 1.2.3.4 --process /usr/bin/curl  # exception for one program
sudo opensnitch-threatfeeds allow evil.example                     # domain exception
sudo opensnitch-threatfeeds block 1.2.3.4    # always block, even if no feed lists it
sudo opensnitch-threatfeeds block bad.example
sudo opensnitch-threatfeeds remove 1.2.3.4   # delete the exceptions/blocks for this IP/domain
journalctl -u opensnitch-threatfeeds-update  # update log
```

## Configuration

`/etc/opensnitch-threatfeeds/config.json`:

```json
{
  "abusech_auth_key": "",
  "abuseipdb_api_key": "",
  "abuseipdb_confidence": 90,
  "otx_api_key": "",
  "otx_days": 30,
  "greynoise_block_url": "",
  "feeds": {
    "spamhaus-drop": true, "spamhaus-dropv6": true, "feodo": true,
    "threatfox": true, "et-compromised": true, "dshield": false, "cins-army": false
  },
  "domain_feeds": {
    "threatfox-domains": true, "urlhaus-domains": true, "hagezi-tif-mini": true,
    "openphish": true, "hagezi-tif-medium": true, "phishing-army": true
  },
  "custom_feeds": [
    {"id": "my-list", "name": "Company blocklist",
     "url": "https://example.com/blocklist.txt", "format": "plain"}
  ],
  "exclude": ["203.0.113.0/24"],
  "exclude_domains": ["intranet.example.com"],
  "list_mode": "merged",
  "stale_hours": 48,
  "popular_protect": 1000
}
```

* `custom_feeds[].format`: `plain` (one IP/CIDR per line, `#`/`;` comments) or
  `dshield`.
* `exclude`: IPs or CIDRs that must never be blocked, for example your own
  servers or a partner network. Any feed entry that overlaps one is dropped.
* `exclude_domains`: domains that must never be blocked, including their
  subdomains.
* `--enable` / `--disable` in the installer work for domain feeds too, e.g.
  `--enable phishing-army`.

After editing, run `sudo opensnitch-threatfeeds update`.

> **Don't edit the `001-threatfeed-block-*` rules in the OpenSnitch UI.**
> Saving a `lists` rule in the UI rule editor can silently turn it into an
> *allow* rule. Each update checks both rules and restores `deny` (with a
> warning in the log), and `opensnitch-threatfeeds status` shows their action.
> Make exceptions with `opensnitch-threatfeeds allow IP` or the popup instead.

## Desktop mode: Block / Allow popup

```bash
sudo ./install.sh --desktop "$USER"
```

Then in the OpenSnitch UI set **Preferences → Database → File**, for example
`~/.config/opensnitch/opensnitch.sqlite3`, and restart the UI. Make sure that
path is a file, not a folder you created yourself.

When a listed IP or domain is blocked, a dialog shows the program, destination, hostname
and the feed that listed it, with three choices:

* **Block**: permanent deny rule for that IP or domain, no more popups for it.
* **Allow (this app)**: exception for that IP or domain and that program only.
* **Allow (all apps)**: exception for that IP or domain for every program.

No answer within 2 minutes keeps it blocked and asks again after 15 minutes.
The popup needs `zenity`.

OpenSnitch rules can only allow or deny; there is no "ask" rule. That is why
the connection is always blocked first and the popup decides what happens to
later connections.

## Uninstall

```bash
sudo ./uninstall.sh          # keeps config + your exceptions
sudo ./uninstall.sh --purge  # removes everything (OpenSnitch itself stays installed)
```

## Notes and limitations

* **Outgoing only.** OpenSnitch filters connections that programs on this
  machine make. For inbound filtering use nftables/ipset with the same list
  files (`/etc/opensnitchd/threatfeeds/`).
* On a headless server OpenSnitch does not log each blocked connection by
  default. To see blocks, set `"LogLevel": 0` (debug) in
  `/etc/opensnitchd/default-config.json` temporarily, or connect an OpenSnitch
  UI to the node.
* Requires OpenSnitch ≥ 1.5 (for `lists.nets` rules). Tested with 1.6.9.
* The default domain lists hold about 550,000 names. OpenSnitch keeps them in
  memory: with all default IP and domain lists, opensnitchd used about 130 MB
  on the test machine. On small servers, disable the big lists, e.g.
  `--disable hagezi-tif-medium --disable phishing-army` (about 90 MB).
* Respect each feed's terms of use. Spamhaus DROP and the abuse.ch feeds are
  free to use. DShield is CC BY-NC-SA.

## License

MIT, see [LICENSE](LICENSE).
