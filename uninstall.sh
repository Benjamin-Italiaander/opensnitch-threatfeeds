#!/usr/bin/env bash
# Remove opensnitch-threatfeeds. OpenSnitch itself is left installed.
#   sudo ./uninstall.sh          # keep config (abuse.ch key) and your 000-threatfeed-* exceptions
#   sudo ./uninstall.sh --purge  # remove those too
set -euo pipefail

PURGE=0
[[ "${1:-}" == "--purge" ]] && PURGE=1
[[ $EUID -eq 0 ]] || { echo "run as root: sudo $0 $*" >&2; exit 1; }

RULES_DIR="$(python3 -I -c '
import json, sys
try:
    print((json.load(open(sys.argv[1])).get("Rules", {}).get("Path") or "/etc/opensnitchd/rules").rstrip("/"))
except Exception:
    print("/etc/opensnitchd/rules")' /etc/opensnitchd/default-config.json)"

systemctl disable --now opensnitch-threatfeeds-update.timer 2>/dev/null || true
systemctl stop opensnitch-threatfeeds-update.service 2>/dev/null || true
rm -f /etc/systemd/system/opensnitch-threatfeeds-update.service \
      /etc/systemd/system/opensnitch-threatfeeds-update.timer
systemctl daemon-reload

if [[ -f /etc/systemd/user/opensnitch-threatfeeds-alerts.service ]]; then
    # stop the popup for every logged-in user
    for uid in $(loginctl list-users --no-legend 2>/dev/null | awk '{print $1}'); do
        user="$(id -nu "$uid" 2>/dev/null)" || continue
        systemctl --user -M "$user@" disable --now opensnitch-threatfeeds-alerts.service >/dev/null 2>&1 || true
    done
    rm -f /etc/systemd/user/opensnitch-threatfeeds-alerts.service
    rm -f /home/*/.config/systemd/user/graphical-session.target.wants/opensnitch-threatfeeds-alerts.service
fi

rm -f "$RULES_DIR"/001-threatfeed-block-ips.json "$RULES_DIR"/001-threatfeed-block-nets.json \
      "$RULES_DIR"/001-threatfeed-block-domains.json
rm -rf /etc/opensnitchd/threatfeeds/ips /etc/opensnitchd/threatfeeds/nets \
       /etc/opensnitchd/threatfeeds/domains /etc/opensnitchd/threatfeeds/merged /etc/opensnitchd/threatfeeds/.tmp /etc/opensnitchd/threatfeeds/.cache
rmdir /etc/opensnitchd/threatfeeds 2>/dev/null || true
rm -f /usr/local/bin/opensnitch-threatfeeds
rm -rf /usr/local/lib/opensnitch-threatfeeds

if [[ $PURGE -eq 1 ]]; then
    rm -f "$RULES_DIR"/000-threatfeed-*.json
    rm -rf /etc/opensnitch-threatfeeds
    echo "Removed everything, including config and exceptions."
else
    echo "Removed. Kept /etc/opensnitch-threatfeeds (config) and $RULES_DIR/000-threatfeed-* (exceptions)."
    echo "Use --purge to remove those as well."
fi
