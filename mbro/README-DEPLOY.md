# manifestbro — Selbst gehostet (Smartys-Mirror)

Kein RootMyTV, kein Cloud-Dienst von Dritten: das Werkzeug, die Hilfsdateien und die
Quelle liegen auf dem eigenen Server.

## Harte technische Grenze (zuerst lesen)

Der Rootvorgang läuft **auf dem Rechner des Nutzers im selben Netz wie der Fernseher**,
nicht auf dem Webserver:

- SSDP-Discovery + SSAP-Pairing gehen vom Rechner zum TV (LAN).
- Der TV lädt sich während des Rootens Seiten und Skripte vom Rechner
  (`http://<rechner-ip>:50000`), nicht aus dem Internet.
- flipperbro braucht zusätzlich Devmode-SSH **zum TV** (Port 9922, LAN).

Ein öffentlicher Server kann einen fremden, NAT'ten Fernseher nicht rooten. Was der
Server leisten kann: die Dateien liefern, damit der Nutzer nichts von GitHub ziehen muss —
und genau das ist hier gebaut.

## Was der Server ausliefert

```
/                                   Startseite (Anleitung, Risiken, Lizenzen)
/download/manifestbro.zip           Werkzeug (Python, gepatchte Download-Quelle)
/download/manifestbro-source.zip    AGPL-Pflicht: vollständiger Quellcode
/assets/mbro/telnetd                Hilfsbinary für den TV (ARM)
/assets/mbro/hbc.ipk                webOS Homebrew Channel 0.8.0
/assets/mbro/flipper                flipper-Helfer für webOS 7.6.0+/04.60.92+
/licenses/manifestbro-AGPL-3.0.txt  Lizenztext
```

Der Pfad `/assets/mbro/` ist **fest verdrahtet** im Patch (siehe unten) — wer ihn ändert,
muss beide Stellen ziehen.

## Der Patch (einzige Änderung am Original)

`src/launcher.py`, Block `downloads`:

```python
asset_base = os.environ.get("MANIFESTBRO_ASSET_BASE", "https://root.smartys.tech/assets/mbro").rstrip("/")
downloads = {
    "webroot/assets/telnetd": f"{asset_base}/telnetd",
    "webroot/assets/hbc.ipk": f"{asset_base}/hbc.ipk",
    "webroot/assets/flipperbro/flipper": f"{asset_base}/flipper",
}
```

- Domain ändern = diese eine Zeile ändern, ZIPs neu bauen.
- Testen ohne Server: `MANIFESTBRO_ASSET_BASE=http://127.0.0.1:8795/assets/mbro python3 launcher.py --download-only`
- Original zieht dieselben Dateien von `webosbrew/webos-homebrew-channel` (telnetd, hbc.ipk)
  und `slatinsky/manifestbro` releases (flipper).

## Deploy

Statische Dateien, kein Node, kein Build — `public/` ist der Webroot:

```bash
rsync -a --delete public/ smarty@hostinger:~/docker-host/mbro/app/
```

nginx (Ausschnitt): `root`, `try_files $uri $uri/ =404;`, Typen für
`ipk`, `sh`, `woff2` als `application/octet-stream` (sonst lädt der TV-Browser die
Installer-Datei nicht sauber). Hinter Traefik: Router auf die (Sub-)Domain, keine
Ports öffentlich — Wildcard-DNS `*.smartys.tech` → 153.92.222.40 existiert bereits.

## AGPL-3.0 — was Pflicht ist

- Lizenztext mitliefern (liegt in `/licenses/`).
- Quellcode zum Download anbieten (`/download/manifestbro-source.zip`) — der Patch ist
  eine Änderung, also muss die geänderte Fassung verfügbar sein.
- Kein „Umbenennen und verschweigen": Herkunft (slatinsky, webosbrew) auf der Seite nennen.

## Neu bauen (nach Änderungen an src/)

```bash
cd src && rm -rf logs
zip -qr ../public/download/manifestbro.zip .
cp ../public/download/manifestbro.zip ../public/download/manifestbro-source.zip
```
