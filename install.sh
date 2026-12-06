#!/usr/bin/env bash
# Install / upgrade opensnitch-threatfeeds. Safe to re-run (that is how you upgrade).
#
#   sudo ./install.sh                         # headless server
#   sudo ./install.sh --key-file ~/abuse.key  # with abuse.ch Auth-Key (enables ThreatFox)
#   sudo ./install.sh --desktop "$USER"       # also install the Block/Allow popup for a desktop user
#
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESTDIR="${DESTDIR:-}"            # for packaging/testing: install into a staging root
PREFIX="/usr/local"
LIB_DIR="$PREFIX/lib/opensnitch-threatfeeds"
BIN="$PREFIX/bin/opensnitch-threatfeeds"
CONF_DIR="/etc/opensnitch-threatfeeds"
CONF="$CONF_DIR/config.json"
UNIT_DIR="/etc/systemd/system"
USER_UNIT_DIR="/etc/systemd/user"
OS_CONF="/etc/opensnitchd/default-config.json"
MIN_OPENSNITCH="1.5.0"

KEY="${ABUSECH_AUTH_KEY:-}"
ABUSEIPDB_KEY="${ABUSEIPDB_API_KEY:-}"
OTX_KEY="${OTX_API_KEY:-}"
GREYNOISE_URL="${GREYNOISE_BLOCK_URL:-}"
DESKTOP_USER=""
INSTALL_OPENSNITCH=1
RUN_UPDATE=1
ENABLE_FEEDS=()
DISABLE_FEEDS=()
LIST_MODE=""

usage() {
    cat <<'EOF'
Usage: sudo ./install.sh [options]

  --key KEY               abuse.ch Auth-Key (enables ThreatFox). Prefer --key-file or the
                          ABUSECH_AUTH_KEY environment variable (keeps it out of shell history).
  --key-file FILE         read the abuse.ch Auth-Key from FILE (ThreatFox + URLhaus)
  --abuseipdb-key-file F  AbuseIPDB API key (or env ABUSEIPDB_API_KEY)
  --otx-key-file FILE     AlienVault OTX API key (or env OTX_API_KEY)
  --greynoise-url-file F  GreyNoise Block personal list URL (or env GREYNOISE_BLOCK_URL)
  --enable FEED           enable a feed (repeatable), e.g. --enable dshield
  --disable FEED          disable a feed (repeatable)
  --list-mode MODE        merged (default): OpenSnitch loads one deduplicated list per type
                          per-feed: OpenSnitch loads every feed's list separately
  --desktop USER          also install the Block/Allow popup service for desktop USER
  --no-opensnitch-install fail instead of installing OpenSnitch when it is missing
  --no-update             do not download the feeds now (the timer will do it)
  -h, --help              show this help

Feeds: spamhaus-drop spamhaus-dropv6 feodo threatfox et-compromised (default on)
       dshield cins-army (default off)
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --key) KEY="${2:?--key needs a value}"; shift 2 ;;
        --key-file) KEY="$(tr -d '[:space:]' < "${2:?--key-file needs a path}")"; shift 2 ;;
        --abuseipdb-key-file) ABUSEIPDB_KEY="$(tr -d '[:space:]' < "${2:?}")"; shift 2 ;;
        --otx-key-file) OTX_KEY="$(tr -d '[:space:]' < "${2:?}")"; shift 2 ;;
        --greynoise-url-file) GREYNOISE_URL="$(tr -d '[:space:]' < "${2:?}")"; shift 2 ;;
        --enable) ENABLE_FEEDS+=("${2:?}"); shift 2 ;;
        --disable) DISABLE_FEEDS+=("${2:?}"); shift 2 ;;
        --list-mode) LIST_MODE="${2:?}"; shift 2
                     [[ "$LIST_MODE" == merged || "$LIST_MODE" == per-feed ]] || { echo "--list-mode: merged or per-feed" >&2; exit 2; } ;;
        --desktop) DESKTOP_USER="${2:?--desktop needs a user name}"; shift 2 ;;
        --no-opensnitch-install) INSTALL_OPENSNITCH=0; shift ;;
        --no-update) RUN_UPDATE=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

say()  { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARNING:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
staging() { [[ -n "$DESTDIR" ]]; }

if ! staging && [[ $EUID -ne 0 ]]; then
    die "run as root: sudo $0 $*"
fi

command -v python3 >/dev/null || die "python3 is required"
python3 -c 'import sys; sys.exit(sys.version_info < (3, 8))' || die "python3 >= 3.8 is required"

version_ge() { [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" == "$2" ]]; }

# ---------------------------------------------------------------- OpenSnitch
install_opensnitch_from_github() {
    local arch pattern tmp url
    arch="$(uname -m)"
    if command -v apt-get >/dev/null; then
        case "$arch" in x86_64) arch=amd64 ;; aarch64) arch=arm64 ;; armv7l) arch=armhf ;; i?86) arch=i386 ;; esac
        pattern="^opensnitch_[0-9][^/]*_${arch}\\.deb$"
    elif command -v dnf >/dev/null || command -v zypper >/dev/null || command -v yum >/dev/null; then
        pattern="^opensnitch-[0-9][^/]*\\.${arch}\\.rpm$"
    else
        return 1
    fi
    say "Fetching the OpenSnitch daemon package from GitHub releases"
    url="$(python3 -I - "$pattern" <<'PY'
import json, re, sys, urllib.request
req = urllib.request.Request("https://api.github.com/repos/evilsocket/opensnitch/releases/latest",
                             headers={"User-Agent": "opensnitch-threatfeeds-installer"})
rel = json.load(urllib.request.urlopen(req, timeout=60))
for a in rel.get("assets", []):
    if re.match(sys.argv[1], a["name"]):
        print(a["browser_download_url"]); break
PY
)" || return 1
    [[ -n "$url" ]] || return 1
    tmp="$(mktemp -d)"
    local pkg="$tmp/${url##*/}" rc=0
    python3 -I -c 'import sys,urllib.request; urllib.request.urlretrieve(sys.argv[1], sys.argv[2])' \
        "$url" "$pkg" || rc=1
    if [[ $rc -eq 0 ]]; then
        if command -v apt-get >/dev/null; then
            DEBIAN_FRONTEND=noninteractive apt-get install -y "$pkg" || rc=1
        elif command -v dnf >/dev/null; then
            dnf install -y "$pkg" || rc=1
        elif command -v zypper >/dev/null; then
            zypper --non-interactive install --allow-unsigned-rpm "$pkg" || rc=1
        else
            yum install -y "$pkg" || rc=1
        fi
    fi
    rm -rf "$tmp"
    return $rc
}

install_opensnitch() {
    say "OpenSnitch is not installed - installing it"
    if command -v apt-get >/dev/null; then
        apt-get update -qq || true
        if apt-cache policy opensnitch 2>/dev/null | grep -q 'Candidate: [0-9]'; then
            DEBIAN_FRONTEND=noninteractive apt-get install -y opensnitch && return 0
        fi
    elif command -v dnf >/dev/null; then
        dnf install -y opensnitch && return 0
    elif command -v zypper >/dev/null; then
        zypper --non-interactive install opensnitch && return 0
    elif command -v pacman >/dev/null; then
        pacman -S --noconfirm --needed opensnitch && return 0
    fi
    install_opensnitch_from_github && return 0
    die "could not install OpenSnitch automatically; install it from https://github.com/evilsocket/opensnitch/releases and re-run"
}

if ! staging; then
    if ! command -v opensnitchd >/dev/null; then
        [[ $INSTALL_OPENSNITCH -eq 1 ]] || die "OpenSnitch (opensnitchd) is not installed"
        install_opensnitch
    fi
    OS_VER="$(opensnitchd -version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1 || true)"
    if [[ -n "$OS_VER" ]] && ! version_ge "$OS_VER" "$MIN_OPENSNITCH"; then
        die "OpenSnitch $OS_VER is too old (lists.nets rules need >= $MIN_OPENSNITCH)"
    fi
    say "OpenSnitch ${OS_VER:-(unknown version)} found"

    if [[ -f "$OS_CONF" ]]; then
        DEFAULT_ACTION="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("DefaultAction",""))' "$OS_CONF" 2>/dev/null || true)"
        if [[ "$DEFAULT_ACTION" != "allow" ]]; then
            warn "$OS_CONF has DefaultAction=\"$DEFAULT_ACTION\". On a headless server (no OpenSnitch UI)"
            warn "every connection without a matching rule gets that action. Use \"allow\" unless you"
            warn "have written allow rules for everything the server needs."
        fi
    fi
fi

RULES_DIR="$(python3 -I -c '
import json, sys
try:
    print((json.load(open(sys.argv[1])).get("Rules", {}).get("Path") or "/etc/opensnitchd/rules").rstrip("/"))
except Exception:
    print("/etc/opensnitchd/rules")' "$DESTDIR$OS_CONF")"
say "OpenSnitch rules directory: $RULES_DIR"

# ---------------------------------------------------------------- files
say "Installing $BIN"
install -d -m 755 "$DESTDIR$LIB_DIR" "$DESTDIR$PREFIX/bin"
install -m 755 "$SRC_DIR/opensnitch-threatfeeds" "$DESTDIR$LIB_DIR/opensnitch-threatfeeds"
ln -sfn "$LIB_DIR/opensnitch-threatfeeds" "$DESTDIR$BIN"
install -d -m 755 "$DESTDIR$RULES_DIR" "$DESTDIR/etc/opensnitchd/threatfeeds"

say "Configuring $CONF"
install -d -m 700 "$DESTDIR$CONF_DIR"
# Migrate the key from an earlier per-user setup if none was given.
if [[ -z "$KEY" && -n "$DESKTOP_USER" && ! -f "$DESTDIR$CONF" ]]; then
    OLD_CONF="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)/.config/opensnitch-threatfeeds/config.json"
    if [[ -r "$OLD_CONF" ]]; then
        KEY="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("abusech_auth_key",""))' "$OLD_CONF" || true)"
        [[ -n "$KEY" ]] && say "Imported abuse.ch key from $OLD_CONF"
    fi
fi
OSTF_DEFAULTS="$(python3 -I "$SRC_DIR/opensnitch-threatfeeds" defaults)" OSTF_KEY="$KEY" OSTF_ABUSEIPDB="$ABUSEIPDB_KEY" OSTF_OTX="$OTX_KEY" OSTF_GREYNOISE="$GREYNOISE_URL" OSTF_LIST_MODE="$LIST_MODE" python3 -I - "$DESTDIR$CONF" "$(IFS=,; echo "${ENABLE_FEEDS[*]-}")" "$(IFS=,; echo "${DISABLE_FEEDS[*]-}")" <<'PY'
import json, os, sys
path, enable, disable = sys.argv[1], sys.argv[2], sys.argv[3]
defaults = json.loads(os.environ["OSTF_DEFAULTS"])
cfg = {}
if os.path.exists(path):
    with open(path) as f:
        cfg = json.load(f)
for k, v in defaults.items():
    cfg.setdefault(k, v)
for section in ("feeds", "domain_feeds"):    # list every known feed so it is easy to toggle
    for feed, on in defaults[section].items():
        cfg[section].setdefault(feed, on)
for envname, cfgkey in (("OSTF_KEY", "abusech_auth_key"), ("OSTF_ABUSEIPDB", "abuseipdb_api_key"),
                         ("OSTF_OTX", "otx_api_key"), ("OSTF_GREYNOISE", "greynoise_block_url")):
    if os.environ.get(envname, "").strip():
        cfg[cfgkey] = os.environ[envname].strip()
if os.environ.get("OSTF_LIST_MODE"):
    cfg["list_mode"] = os.environ["OSTF_LIST_MODE"]
for names, on in ((enable, True), (disable, False)):
    for f in filter(None, names.split(",")):
        section = "domain_feeds" if f in defaults["domain_feeds"] else "feeds"
        if f not in defaults[section]:
            print(f"warning: unknown feed {f!r}", file=sys.stderr)
        cfg[section][f] = on
fd = os.open(path + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
os.replace(path + ".new", path)
PY
chmod 600 "$DESTDIR$CONF"

say "Installing systemd units"
install -d -m 755 "$DESTDIR$UNIT_DIR"
RW_PATHS="/etc/opensnitchd $CONF_DIR"
case "$RULES_DIR/" in /etc/opensnitchd/*) ;; *) RW_PATHS="$RW_PATHS $RULES_DIR" ;; esac
sed "s#@READWRITE_PATHS@#$RW_PATHS#" "$SRC_DIR/systemd/opensnitch-threatfeeds-update.service" \
    > "$DESTDIR$UNIT_DIR/opensnitch-threatfeeds-update.service"
install -m 644 "$SRC_DIR/systemd/opensnitch-threatfeeds-update.timer" "$DESTDIR$UNIT_DIR/"
chmod 644 "$DESTDIR$UNIT_DIR/opensnitch-threatfeeds-update.service"

# ---------------------------------------------------------------- desktop popup
if [[ -n "$DESKTOP_USER" ]]; then
    staging || getent passwd "$DESKTOP_USER" >/dev/null || die "user $DESKTOP_USER does not exist"
    say "Installing the desktop popup service for $DESKTOP_USER"
    install -d -m 755 "$DESTDIR$USER_UNIT_DIR"
    install -m 644 "$SRC_DIR/systemd/opensnitch-threatfeeds-alerts.service" "$DESTDIR$USER_UNIT_DIR/"
    if ! staging; then
        command -v zenity >/dev/null || warn "zenity is not installed: the popup needs it (e.g. apt install zenity)"
        if command -v setfacl >/dev/null; then
            setfacl -m "u:$DESKTOP_USER:rwx" "$RULES_DIR"
        else
            warn "setfacl not found (package 'acl'): $DESKTOP_USER cannot save Block/Allow choices"
        fi
        HOME_DIR="$(getent passwd "$DESKTOP_USER" | cut -d: -f6)"
        # Remove a pre-repo per-user setup with the same unit names (it would shadow this one).
        for u in opensnitch-threatfeeds-alerts.service opensnitch-threatfeeds-update.timer opensnitch-threatfeeds-update.service; do
            if [[ -f "$HOME_DIR/.config/systemd/user/$u" ]]; then
                systemctl --user -M "$DESKTOP_USER@" disable --now "$u" >/dev/null 2>&1 || true
                rm -f "$HOME_DIR/.config/systemd/user/$u"
                say "Removed old per-user unit $HOME_DIR/.config/systemd/user/$u"
            fi
        done
        systemctl --user -M "$DESKTOP_USER@" daemon-reload >/dev/null 2>&1 || true
        if systemctl --user -M "$DESKTOP_USER@" enable --now opensnitch-threatfeeds-alerts.service >/dev/null 2>&1; then
            say "Popup service enabled and started for $DESKTOP_USER"
        else
            mkdir -p "$HOME_DIR/.config/systemd/user/graphical-session.target.wants"
            ln -sfn "$USER_UNIT_DIR/opensnitch-threatfeeds-alerts.service" \
                "$HOME_DIR/.config/systemd/user/graphical-session.target.wants/opensnitch-threatfeeds-alerts.service"
            chown -R "$DESKTOP_USER:" "$HOME_DIR/.config/systemd"
            say "Popup service enabled for $DESKTOP_USER (starts at next login)"
        fi
        echo "    The popup reads the OpenSnitch UI event log: in the UI set"
        echo "    Preferences -> Database -> File (e.g. ~/.config/opensnitch/opensnitch.sqlite3)."
    fi
fi

if staging; then
    say "Staged install into $DESTDIR (systemctl and downloads skipped)"
    exit 0
fi

# ---------------------------------------------------------------- enable + first run
systemctl daemon-reload
OS_UNIT=opensnitch.service
systemctl cat "$OS_UNIT" >/dev/null 2>&1 || OS_UNIT=opensnitchd.service
systemctl enable --now "$OS_UNIT" >/dev/null 2>&1 || warn "could not enable/start $OS_UNIT"
systemctl enable --now opensnitch-threatfeeds-update.timer >/dev/null

if [[ $RUN_UPDATE -eq 1 ]]; then
    say "Downloading the feeds (ThreatFox can take a minute)"
    if ! systemctl start opensnitch-threatfeeds-update.service; then
        warn "first update reported a problem - see: journalctl -u opensnitch-threatfeeds-update"
    fi
    journalctl -u opensnitch-threatfeeds-update.service -n 20 --no-pager -o cat 2>/dev/null \
        | grep -E '^\[|created rule' || true
fi

echo
"$BIN" status
echo
say "Done. Feeds refresh every 6 hours. Upgrade later with: git pull && sudo ./install.sh"
