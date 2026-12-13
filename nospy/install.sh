#!/bin/sh
# install.sh — LG-Telemetrie-Blockade auf einem gerooteten webOS-Fernseher einrichten.
#
# Aufruf direkt auf dem TV (per SSH oder im Homebrew-SSH):
#   curl -fsSL https://rootmylg.smartys.tech/nospy/install.sh | sh
#
# Setzt /etc/hosts-Blockade + Boot-Hook. Rueckgaengig: /home/root/lg-nospy/lg-nospy.sh off
set -e

SITE="https://rootmylg.smartys.tech/nospy"
BASE="/home/root/lg-nospy"

[ "$(id -u)" = "0" ] || { echo "FEHLER: als root ausfuehren (root@<tv-ip>)." >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { echo "FEHLER: curl fehlt auf diesem Geraet." >&2; exit 1; }

mkdir -p "$BASE"

echo "→ Skript laden"
curl -fsSL --max-time 30 "$SITE/lg-nospy.sh" -o "$BASE/lg-nospy.sh"
echo "→ Domain-Liste laden"
curl -fsSL --max-time 30 "$SITE/lg-blocklist.hosts" -o "$BASE/lg-blocklist.hosts"

chmod +x "$BASE/lg-nospy.sh"

n=$(grep -c '^0\.0\.0\.0 ' "$BASE/lg-blocklist.hosts" || echo 0)
[ "$n" -ge 100 ] || { echo "FEHLER: Liste unplausibel ($n Eintraege) - Abbruch." >&2; exit 1; }

echo "→ Blockade setzen"
"$BASE/lg-nospy.sh" on
echo
"$BASE/lg-nospy.sh" status
echo
echo "Fertig. Rueckgaengig machen: $BASE/lg-nospy.sh off"
