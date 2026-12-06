# opensnitch-threatfeeds

Automatically block connections to IP addresses that appear on public threat
lists, using the [OpenSnitch](https://github.com/evilsocket/opensnitch)
application firewall. Built for **headless Linux servers** (install, forget, it
keeps blocking), with an optional **Block / Allow popup** for desktops.

| Feed | What it lists | Default |
|---|---|---|
| [Spamhaus DROP](https://www.spamhaus.org/blocklists/do-not-route-or-peer/) (IPv4 + IPv6) | hijacked / criminal netblocks | on |
| [abuse.ch ThreatFox](https://threatfox.abuse.ch/) | malware C2 / payload IPs (needs free Auth-Key) | on |
| [abuse.ch Feodo Tracker](https://feodotracker.abuse.ch/) | botnet C2 servers | on |
| [Emerging Threats compromised](https://rules.emergingthreats.net/blockrules/) | known compromised hosts | on |
| [DShield block list](https://feeds.dshield.org/block.txt) | top attacking /24s (mostly inbound scanners) | off |
| [CINS Army](https://cinsscore.com/) | poor-reputation IPs (mostly inbound attackers) | off |

You can add your own feeds too (see [Configuration](#configuration)).

## How it works

```
 systemd timer (every 6 h)
        │
        ▼
 opensnitch-threatfeeds update ──► /etc/opensnitchd/threatfeeds/ips/*.txt   (single IPs)
   downloads + cleans the feeds    /etc/opensnitchd/threatfeeds/nets/*.txt  (CIDR ranges)
                                          │  OpenSnitch reloads changed lists automatically
                                          ▼
 opensnitchd rules  001-threatfeed-block-ips   deny  dest IP in lists.ips
                    001-threatfeed-block-nets  deny  dest IP in lists.nets
                    000-threatfeed-allow-*     your exceptions (checked first)
```

* Every **outgoing** connection from any program to a listed IP is dropped
  before it is made.
* Private, loopback, link-local, multicast and reserved addresses are never
  blocked, and neither is anything in your `exclude` list.
* If a download fails, the previous list stays active.
* Everything else keeps working: on a headless server, OpenSnitch's
  `DefaultAction` (normally `allow`) applies to all other traffic.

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
> curl -fsSL https://github.com/Benjamin-Italiaander/opensnitch-threatfeeds/archive/refs/heads/main.tar.gz | tar xz
> cd opensnitch-threatfeeds-main && sudo ./install.sh
> ```
>
> To upgrade, download the tarball again and re-run `install.sh`.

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
| `--enable FEED` / `--disable FEED` | toggle feeds, e.g. `--enable dshield` (repeatable) |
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
* keeps the last good copy when a download is refused (HTTP 429).

The quota may apply per Auth-Key. If many machines share one key, they compete
for the same 4 downloads a day. For more than about 3 machines, give each its
own key (free at <https://auth.abuse.ch/>).

## Usage

```bash
opensnitch-threatfeeds status                # feeds, counts, last update, rules, timer
sudo opensnitch-threatfeeds update           # refresh now
opensnitch-threatfeeds check 1.2.3.4         # which feed lists this IP? (exit code 3 = listed)
sudo opensnitch-threatfeeds allow 1.2.3.4                          # exception for all programs
sudo opensnitch-threatfeeds allow 1.2.3.4 --process /usr/bin/curl  # exception for one program
sudo opensnitch-threatfeeds block 1.2.3.4    # always block, even if no feed lists it
sudo opensnitch-threatfeeds remove 1.2.3.4   # delete the exceptions/blocks for this IP
journalctl -u opensnitch-threatfeeds-update  # update log
```

## Configuration

`/etc/opensnitch-threatfeeds/config.json`:

```json
{
  "abusech_auth_key": "",
  "feeds": {
    "spamhaus-drop": true, "spamhaus-dropv6": true, "feodo": true,
    "threatfox": true, "et-compromised": true, "dshield": false, "cins-army": false
  },
  "custom_feeds": [
    {"id": "my-list", "name": "Company blocklist",
     "url": "https://example.com/blocklist.txt", "format": "plain"}
  ],
  "exclude": ["203.0.113.0/24"]
}
```

* `custom_feeds[].format`: `plain` (one IP/CIDR per line, `#`/`;` comments) or
  `dshield`.
* `exclude`: IPs or CIDRs that must never be blocked, for example your own
  servers or a partner network. Any feed entry that overlaps one is dropped.

After editing, run `sudo opensnitch-threatfeeds update`.

## Desktop mode: Block / Allow popup

```bash
sudo ./install.sh --desktop "$USER"
```

Then in the OpenSnitch UI set **Preferences → Database → File**, for example
`~/.config/opensnitch/opensnitch.sqlite3`, and restart the UI. Make sure that
path is a file, not a folder you created yourself.

When a listed IP is blocked, a dialog shows the program, destination, hostname
and the feed that listed it, with three choices:

* **Block**: permanent deny rule for that IP, no more popups for it.
* **Allow (this app)**: exception for that IP and that program only.
* **Allow (all apps)**: exception for that IP for every program.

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
* Respect each feed's terms of use. Spamhaus DROP and the abuse.ch feeds are
  free to use. DShield is CC BY-NC-SA.

## License

MIT, see [LICENSE](LICENSE).
