# Smartys LG Funk Killer

Werkzeuge, mit denen ein gerooteter LG-Fernseher (webOS) aufhört, nach Hause zu funken:
Werbung, ACR-/Szenen-Erkennung, Telemetrie und die LG-Backends.

Projektordner: `~/Gewerbe/lg-root` · Chat-Projekt: „Smartys LG Funk Killer" (`p_dcd90cb9`)

**Seiten:** [Rooten im TV-Browser](https://rootmylg.smartys.tech/) ·
[Anleitung webOS 4–11.2](https://rootmylg.smartys.tech/lg-fernseher-rooten.html) ·
[Werbung, ACR und Telemetrie abschalten](https://rootmylg.smartys.tech/werbung-abschalten.html)

## Harte Regel: Portal-Link

Jede HTML-Seite unter `rootmylg.smartys.tech` traegt oben eine Leiste
`<- Smartys Portal` auf `https://smartys.tech/` und unten die Rechts-Links
(Impressum, Datenschutz, AGB) auf dieselbe Domain. Neue Seiten ohne diesen Link
gehen nicht live.

Pruefen:

```sh
sh deploy/check-portal-links.sh          # lokal, site/*.html
sh deploy/check-portal-links.sh --live   # was wirklich ausgeliefert wird
```

Exit-Code 1 = Regel verletzt, Deploy abbrechen.

## Was hier liegt

| Ordner | Inhalt |
|---|---|
| `funkiller/` | Die webOS-App **Smartys LG Funk Killer** (Quelle + gebautes IPK) |
| `nospy/` | Das Herz: `lg-nospy.sh` (on/off/status/update), `lg-blocklist.hosts` (699 Domains), `install.sh` |
| `site/` | Live-Webroot von `rootmylg.smartys.tech` (RootMyTV-Browser-Methode, Disclaimer, nospy-Downloads) |
| `mbro/` | manifestbro-Spiegel (Fallback-Rootmethode, Assets selbst gehostet) |
| `deploy/` | Compose + Traefik-Route für den Webauftritt |
| `adguard/` | AdGuard Home als lokaler Resolver für Wildcard-Sperren (`*.lge.com`) |
| `staging/smartys-site/` | AGB/Datenschutz-Seiten |

## App (Stand 13.12.2026)

- ID `com.smartys.funkiller`, Version **0.1.4**, Paket `com.smartys.funkiller_0.1.4_all.ipk`
- Läuft über den Homebrew Channel: `luna://org.webosbrew.hbchannel.service/exec` (uid 0)
- UI: Funk abschalten / einschalten / Liste aktualisieren / Status, Protokollfenster
- Zurück-Taste und „Beenden"-Button schließen die App
- Nutzlast (`lg-nospy.sh` + Liste) wird beim Start aus dem App-Verzeichnis nach `/home/root/lg-nospy` gelegt
- Icon: Smartys-Auge in Gold, dunkles Navy-Feld, rotes X (FLUX/ComfyUI), 80 px + 130 px

## Installieren / neu bauen

```sh
cd ~/Gewerbe/lg-root/funkiller
ares-package app                       # erzeugt com.smartys.funkiller_<ver>_all.ipk
# auf den TV (HBC-Dienst, Hash ist Pflicht):
H=$(sha256sum *.ipk | cut -d' ' -f1)
ssh root@<tv> "luna-send -n 12 -w 120000 luna://org.webosbrew.hbchannel.service/install \
  '{\"ipkUrl\":\"https://rootmylg.smartys.tech/nospy/<datei>.ipk\",\"ipkHash\":\"$H\"}'"
```
Hinweis: `luna-send` vom SSH aus braucht ein PTY (`ssh -tt`), sonst kommt keine Antwort.
Veröffentlichen: IPK nach `site/nospy/` legen und `site/` nach `hostinger:~/docker-host/lgroot/app/` syncen.

## Mess-Stand (TV 192.168.1.87, 13.12.2026 ~02:00)

Dicht (Auflösung `0.0.0.0`): `ad.lgsmartad.com`, `lgads.adsmeasurement.com`,
`ae-ad-lgsmartad-com.aws-prd.net`, `alphonso.tv`.

Noch offen (aufgelöst + HTTPS 200): `us.lgtvsdp.com` (44.255.138.9), `kr.lgtvsdp.com`,
`ngfts.lge.com` (23.197.114.76 — hatte 2 offene Verbindungen), `us.info.lgsmartad.com`,
`lge.com`, `www.lge.com`, `lgappstv.com`, `lgthinq.com`, `adsmeasurement.com`.

Grund: `/etc/hosts` kennt nur exakte Namen (keine Wildcards) und wirkt nicht rückwirkend.
Lösung in Arbeit: AdGuard Home lokal als Resolver des TVs (`adguard/`) mit `||lge.com^`-Regeln,
optional zusätzlich `iptables DROP` auf per DoH aufgelöste LG-IPs.

## Grenzen

- `/etc/hosts` ist auf webOS ein tmpfs → Boot-Hook `/var/lib/webosbrew/init.d/60-lg-nospy` setzt neu.
- Domain-Blockade greift nicht bei hart kodierten IPs; dafür ist die IP-Ebene da.
- Firmware-Updates von LG sind mit der Blockade ebenfalls tot (bewusst).
