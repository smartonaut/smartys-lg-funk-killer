#!/bin/sh
# check-portal-links.sh — prueft die harte Regel dieses Projekts:
# JEDE HTML-Seite unter rootmylg.smartys.tech muss auf das Portal smartys.tech verlinken.
#
# Aufruf lokal:   sh deploy/check-portal-links.sh           (prueft site/*.html)
# Aufruf live:    sh deploy/check-portal-links.sh --live    (prueft die ausgelieferten Seiten)
set -u

DIR=$(CDPATH= cd -- "$(dirname -- "$0")/../site" && pwd)
FAIL=0

pruef_datei() {
    name=$1; pfad=$2
    if grep -q 'href="https://smartys\.tech/"' "$pfad"; then
        echo "  OK    $name"
    else
        echo "  FEHLT $name  (kein Link auf https://smartys.tech/)"
        FAIL=1
    fi
}

if [ "${1:-}" = "--live" ]; then
    echo "Live-Pruefung rootmylg.smartys.tech:"
    for p in "" lg-fernseher-rooten.html werbung-abschalten.html check.html stage1.html stage2.html warning.html; do
        tmp=$(mktemp)
        URL="https://rootmylg.smartys.tech/$p"
        curl -s --max-time 15 "$URL" -o "$tmp"
        pruef_datei "$p" "$tmp"
        rm -f "$tmp"
    done
else
    echo "Lokale Pruefung $DIR:"
    for f in "$DIR"/*.html; do
        pruef_datei "$(basename "$f")" "$f"
    done
fi

if [ "$FAIL" -ne 0 ]; then
    echo ""
    echo "Regel verletzt: Portal-Link fehlt. Vor dem Deploy nachziehen."
    exit 1
fi
echo ""
echo "Alle Seiten verlinken das Portal."
