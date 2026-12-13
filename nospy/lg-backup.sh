#!/bin/sh
# lg-backup.sh — sichert alles, was den Root-Zustand eines webOS-TVs ausmacht.
#
# Sichert: Homebrew-Channel-App + Service, /var/lib/webosbrew (startup.sh, init.d-Hooks),
# /home/root/lg-nospy (Blockliste, Skripte), Dev-Mode-/Update-Flags, Hosts-Original.
#
# Nutzung:  lg-backup.sh            Sicherung nach /home/root/backups/ anlegen
#           lg-backup.sh list       vorhandene Sicherungen zeigen
#           lg-backup.sh restore X  Sicherung X zurueckspielen (nach Re-Root)
#
# Die Datei danach vom PC holen:  scp root@<tv>:/home/root/backups/lg-backup-*.tgz .
set -u

DEST=/home/root/backups
STAMP=$(date '+%Y%m%d-%H%M')
OUT=$DEST/lg-backup-$STAMP.tgz

mkdir -p "$DEST"

do_backup() {
    LIST=$DEST/.liste.$$
    : > "$LIST"

    add() { [ -e "$1" ] && echo "$1" >> "$LIST" || true; }

    add /var/lib/webosbrew/startup.sh
    add /var/lib/webosbrew/init.d
    add /var/lib/webosbrew/odin_agent.sh
    add /var/lib/webosbrew/odin-resume.sh
    add /var/lib/webosbrew/sshd
    add /media/developer/apps/usr/palm/applications/org.webosbrew.hbchannel
    add /media/developer/apps/usr/palm/services/org.webosbrew.hbchannel.service
    add /media/developer/apps/usr/palm/applications/com.smartys.funkiller
    add /home/root/lg-nospy
    add /home/root/odin-units
    add /var/luna/preferences/webosbrew_block_updates
    add /var/luna/preferences/webosbrew_telnet_disabled
    add /var/luna/preferences/webosbrew_sshd_enabled
    add /var/luna/preferences/devmode_enabled

    tar czf "$OUT" -T "$LIST" 2>/dev/null
    n=$(tar tzf "$OUT" 2>/dev/null | wc -l)
    rm -f "$LIST"

    if [ "$n" -lt 20 ]; then
        echo "FEHLER: Sicherung unplausibel klein ($n Eintraege) - $OUT loeschen" >&2
        rm -f "$OUT"
        return 1
    fi
    echo "Sicherung angelegt: $OUT"
    echo "  Eintraege: $n   Groesse: $(stat -c%s "$OUT") B"
    echo "  Jetzt vom PC holen:  scp root@\$(hostname):$OUT ."
}

do_restore() {
    f=$1
    [ -f "$f" ] || { echo "FEHLER: $f nicht gefunden" >&2; exit 1; }
    echo "Spiele $f zurueck ..."
    tar xzf "$f" -C /
    chmod +x /var/lib/webosbrew/startup.sh 2>/dev/null || true
    chmod +x /var/lib/webosbrew/init.d/* 2>/dev/null || true
    chmod +x /home/root/lg-nospy/*.sh 2>/dev/null || true
    echo "Fertig. Danach neu starten: reboot"
}

case "${1:-backup}" in
    backup)  do_backup ;;
    list)    ls -la "$DEST"/lg-backup-*.tgz 2>/dev/null || echo "keine Sicherung vorhanden" ;;
    restore) shift; do_restore "${1:-}" ;;
    *)       echo "Nutzung: $0 [backup|list|restore <datei>]" >&2; exit 2 ;;
esac
