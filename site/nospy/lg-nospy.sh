#!/bin/sh
# lg-nospy.sh — LG-Telemetrie, ACR und Werbe-Domains direkt am Fernseher blockieren.
#
# Hintergrund: /etc/hosts ist auf webOS ein tmpfs — beschreibbar, aber nach jedem
# Neustart leer. Deshalb schreibt dieses Skript die Blockade und haengt einen
# init.d-Hook in den Homebrew-Channel, der sie beim Booten wieder setzt.
#
# Nutzung:  lg-nospy.sh on       Blockade setzen + Boot-Hook installieren
#           lg-nospy.sh apply    nur jetzt setzen (macht der Hook beim Boot)
#           lg-nospy.sh off      Blockade entfernen (Original-hosts zurueck, Hook raus)
#           lg-nospy.sh status   Zustand + Stichproben
#           lg-nospy.sh update   Liste neu von den Quellen holen (braucht Internet)
#
set -u

BASE=/home/root/lg-nospy
LIST="$BASE/lg-blocklist.hosts"
ORIG="$BASE/hosts.orig"
HOOK=/var/lib/webosbrew/init.d/60-lg-nospy
MARK="# --- blocked by lg-nospy ---"
TESTS="ad.lgsmartad.com lgads.adsmeasurement.com ae-ad-lgsmartad-com.aws-prd.net alphonso.tv"

mkdir -p "$BASE"

fetch_list() {
    # Adblock-Syntax (||domain^) und hosts-Format (0.0.0.0 domain) zu hosts normalisieren
    tmp="$BASE/.fetch.$$"
    : > "$tmp"
    for url in \
        "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/native.lgwebos.txt" \
        "https://raw.githubusercontent.com/hugobatista/lg-tv-ad-block/main/list"
    do
        curl -s --max-time 25 "$url" >> "$tmp" 2>/dev/null || echo "Warnung: $url nicht erreichbar" >&2
    done
    {
        echo "# LG-Telemetrie/ACR/Ads — Hosts-Blockade (lg-nospy), aktualisiert $(date '+%Y-%m-%d %H:%M')"
        echo "# fremde App-CDNs (Prime/Apple/Pluto/Redbox/Utomik/Philips) bewusst nicht enthalten"
        sed -n 's/^||\([A-Za-z0-9._-]*\)\^$/0.0.0.0 \1/p' "$tmp"
        awk '$1=="0.0.0.0" && NF==2 {print "0.0.0.0 " $2}' "$tmp"
    } | grep -viE 'unagi-na\.amazon|amazonvideo|cdn-apple|pluto\.tv|redbox|tubitv|utomik|nvidiagrid|meethue|i\.ibb\.co|b-cdn\.net|pv-cdn\.net|azure-devices|aiv-delivery|aiv-cdn' \
      | awk '!/^#/ && NF { if (!seen[$2]++) print; next } { print }' > "$LIST.new"
    if [ "$(grep -c '^0\.0\.0\.0 ' "$LIST.new")" -lt 100 ]; then
        echo "FEHLER: neue Liste unplausibel klein - alte Liste bleibt." >&2
        rm -f "$LIST.new"; return 1
    fi
    mv "$LIST.new" "$LIST"
    echo "Liste aktualisiert: $(grep -c '^0\.0\.0\.0 ' "$LIST") Domains"
}

apply_hosts() {
    [ -f "$LIST" ] || { echo "FEHLER: $LIST fehlt" >&2; return 1; }
    # Original einmalig sichern, damit 'off' exakt zurueckbauen kann
    [ -f "$ORIG" ] || cp /etc/hosts "$ORIG"
    n=$(grep -c '^0\.0\.0\.0 ' "$LIST")
    new="$BASE/hosts.new"
    {
        # Basiszeilen (localhost etc.) aus dem Original, ohne alte Blockade
        grep -v '^0\.0\.0\.0 ' "$ORIG" | grep -vF "$MARK"
        echo ""
        echo "$MARK ($n Domains, $(date '+%Y-%m-%d %H:%M'))"
        grep '^0\.0\.0\.0 ' "$LIST"
    } > "$new"
    cat "$new" > /etc/hosts || { echo "FEHLER: /etc/hosts nicht schreibbar" >&2; return 1; }
    rm -f "$new"
    echo "Blockade aktiv: $n Domains in /etc/hosts"
}

install_hook() {
    mkdir -p "$(dirname "$HOOK")"
    cat > "$HOOK" <<'EOS'
#!/bin/sh
# vom Homebrew-Channel (run-parts) beim Boot ausgefuehrt
[ -x /home/root/lg-nospy/lg-nospy.sh ] || exit 0
i=0
while [ $i -lt 20 ] && ! ( : >> /etc/hosts ) 2>/dev/null; do sleep 1; i=$((i+1)); done
/home/root/lg-nospy/lg-nospy.sh apply >/dev/null 2>&1
EOS
    chmod +x "$HOOK"
    echo "Boot-Hook installiert: $HOOK"
}

status() {
    n=$(grep -c '^0\.0\.0\.0 ' /etc/hosts 2>/dev/null || echo 0)
    echo "Blockade in /etc/hosts : $n Domains"
    echo "Liste                  : $(grep -c '^0\.0\.0\.0 ' "$LIST" 2>/dev/null || echo 0) Domains"
    echo "Boot-Hook              : $([ -x "$HOOK" ] && echo installiert || echo 'nicht installiert')"
    echo "Original gesichert     : $([ -f "$ORIG" ] && echo "$ORIG" || echo nein)"
    # WICHTIG: "getent ahosts" fragen, nicht "getent hosts" — letzteres liefert bei
    # IPv6-bevorzugter Suche den DNS-Wert und suggeriert eine Luecke, die es nicht gibt.
    echo "--- Stichproben (getent ahosts = so wie Apps aufloesen):"
    for d in $TESTS; do
        printf '  %-38s %s\n' "$d" "$(getent ahosts "$d" | awk 'NR==1{print $1}')"
    done
    printf '  %-38s %s\n' "www.heise.de (Gegenprobe)" "$(getent ahosts www.heise.de | awk 'NR==1{print $1}')"
}

case "${1:-status}" in
    on)      apply_hosts && install_hook ;;
    apply)   apply_hosts ;;
    off)     [ -f "$ORIG" ] && cat "$ORIG" > /etc/hosts && echo "Original wiederhergestellt"
             rm -f "$HOOK" && echo "Boot-Hook entfernt" ;;
    status)  status ;;
    update)  fetch_list && apply_hosts ;;
    *)       echo "Nutzung: $0 on|apply|off|status|update" >&2; exit 2 ;;
esac
