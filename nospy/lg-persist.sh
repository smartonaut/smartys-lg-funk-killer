#!/bin/sh
# lg-persist.sh — haelt den gerooteten Zustand ueber Neustarts und Firmware-Eingaenge hinweg.
#
# Der Homebrew-Channel legt /var/lib/webosbrew/startup.sh an; das laeuft bei jedem Boot
# und ruft run-parts auf /var/lib/webosbrew/init.d/ auf. Genau dort haengen wir uns ein.
#
# Nutzung:  lg-persist.sh install   Hook einrichten (einmalig)
#           lg-persist.sh apply     Massnahmen jetzt setzen (macht der Hook beim Boot)
#           lg-persist.sh status    Zustand pruefen
#           lg-persist.sh off       Hook entfernen (Lockvorkehrungen bleiben bis zum Reboot)
set -u

BASE=/home/root/lg-nospy
LOG=$BASE/lg-persist.log
HOOK=/var/lib/webosbrew/init.d/50-lg-persist
Nospy=$BASE/lg-nospy.sh

mkdir -p "$BASE"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOG" 2>/dev/null || true; }

# Update-Server stumm: HBC liest dieses Flag und verwirft die geladenen Update-Daten.
block_updates() {
    mkdir -p /var/luna/preferences
    : > /var/luna/preferences/webosbrew_block_updates
    rm -f /mnt/lg/cmn_data/swupdate/Image_Update_Info.xml \
          /mnt/lg/cmn_data/swupdate/Package_Update_Info.xml 2>/dev/null
}

# Firmware-Updater ausschalten: /bin/false ueber die Binary binden, laufenden Prozess beenden.
# Der Bind-Mount ist nach einem Neustart weg — deshalb setzt ihn der Hook bei jedem Boot neu.
block_updater() {
    if mount 2>/dev/null | grep -q ' /usr/sbin/update '; then
        return 0
    fi
    if [ -x /usr/sbin/update ]; then
        mount --bind /bin/false /usr/sbin/update 2>/dev/null || \
            log "WARN: bind auf /usr/sbin/update fehlgeschlagen"
    fi
    # NIE "pkill -f /usr/sbin/update": der Suchstring steht in der eigenen
    # Kommandozeile (z.B. in einem SSH-Einzeiler) und killt die eigene Shell.
    # Deshalb exakt auf den Prozessnamen filtern.
    for p in $(pgrep -x update 2>/dev/null); do kill -9 "$p" 2>/dev/null || true; done
}

# Dev-Mode-Flag als Verzeichnis: shutdown.sh entfernt Dateien, aber keine Verzeichnisse
# mit Inhalt. So bleibt der Dev-Mode-Zustand erhalten (HBC-Verhalten aufgreifen).
keep_devmode() {
    if [ -f /var/luna/preferences/devmode_enabled ]; then
        rm -f /var/luna/preferences/devmode_enabled
    fi
    mkdir -p /var/luna/preferences/devmode_enabled
}

apply() {
    # Blockade-Eintraege in /etc/hosts (das eigentliche no-spy-Netz)
    if [ -x "$Nospy" ]; then
        sh "$Nospy" apply >/dev/null 2>&1 || log "WARN: lg-nospy apply fehlgeschlagen"
    else
        log "WARN: $Nospy fehlt"
    fi
    keep_devmode
    block_updates
    block_updater
    log "apply: fertig (hosts=$(grep -c '^0\.0\.0\.0 ' /etc/hosts 2>/dev/null || echo 0))"
}

install_hook() {
    mkdir -p "$(dirname "$HOOK")"
    cat > "$HOOK" <<'EOS'
#!/bin/sh
# von /var/lib/webosbrew/startup.sh (run-parts) bei jedem Boot ausgefuehrt
[ -x /home/root/lg-nospy/lg-persist.sh ] || exit 0
i=0
# /etc/hosts ist ein tmpfs und wird spaet im Boot beschreibbar
while [ $i -lt 20 ] && ! ( : >> /etc/hosts ) 2>/dev/null; do sleep 1; i=$((i+1)); done
/home/root/lg-nospy/lg-persist.sh apply >/dev/null 2>&1
exit 0
EOS
    chmod +x "$HOOK"
    echo "Hook installiert: $HOOK"
}

status() {
    echo "--- Root-Basis"
    if [ -f /var/lib/webosbrew/startup.sh ]; then
        echo "  startup.sh            : vorhanden ($(stat -c%s /var/lib/webosbrew/startup.sh) B)"
    else
        echo "  startup.sh            : FEHLT — Root ueberlebt keinen Neustart!"
    fi
    echo "  init.d-Hooks          : $(ls /var/lib/webosbrew/init.d 2>/dev/null | tr '\n' ' ')"
    if [ -d /media/developer/apps/usr/palm/applications/org.webosbrew.hbchannel ]; then
        echo "  Homebrew Channel      : installiert"
    else
        echo "  Homebrew Channel      : nicht gefunden"
    fi

    echo "--- Dauerhaftigkeit"
    echo "  Persist-Hook          : $([ -x "$HOOK" ] && echo installiert || echo 'nicht installiert')"
    echo "  Update-Flag           : $([ -e /var/luna/preferences/webosbrew_block_updates ] && echo gesetzt || echo 'nicht gesetzt')"
    if mount 2>/dev/null | grep -q ' /usr/sbin/update '; then
        echo "  Updater               : blockiert (bind /bin/false)"
    else
        echo "  Updater               : NICHT blockiert"
    fi
    echo "  Dev-Mode-Flag         : $(if [ -d /var/luna/preferences/devmode_enabled ]; then echo 'Verzeichnis (haltbar)'; elif [ -e /var/luna/preferences/devmode_enabled ]; then echo 'Datei (nicht haltbar)'; else echo fehlt; fi)"
    echo "  Blockade in /etc/hosts: $(grep -c '^0\.0\.0\.0 ' /etc/hosts 2>/dev/null || echo 0) Domains"
    echo "  /etc/hosts Overlay    : $(mount 2>/dev/null | grep -q ' /etc/hosts ' && echo 'bind-Mount aktiv' || echo 'kein Mount')"

    echo "--- Protokoll (letzte 5)"
    tail -5 "$LOG" 2>/dev/null | sed 's/^/  /' || echo "  (noch leer)"
}

case "${1:-status}" in
    install) install_hook && apply ;;
    apply)   apply ;;
    status)  status ;;
    off)     rm -f "$HOOK" && echo "Hook entfernt: $HOOK" ;;
    *)       echo "Nutzung: $0 install|apply|status|off" >&2; exit 2 ;;
esac
