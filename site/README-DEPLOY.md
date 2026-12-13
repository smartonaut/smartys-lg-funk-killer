# RootMyTV-Mirror (Browser-Methode) — Deploy

Statischer Webroot, keine Serverlogik. Der TV-Browser lädt die Exploit-Seiten und das
Homebrew-Channel-Paket **von diesem Server**.

## Zwingend: Domain-Root, nicht Unterpfad

`stage2.html` holt seine Payloads über `window.location.origin + '/files/…'`. Unter einem
Pfad wie `/lg-root/` bricht die Installation ab. Also eigene (Sub-)Domain oder `root`-Mount.

Ebenso zwingend: **gültiges HTTPS-Zertifikat** — der `download`-API-Aufruf des TV-Browsers
läuft nur in einem sicheren Kontext.

## Inhalt

```
/index.html          eigene Startseite: Risiken + Bestätigung -> check.html,
                     dazu der Ausweichweg manifestbro/flipperbro
/check.html          Geräteprüfung (webOS-Version, Dev-Mode) — DAS GATE:
                     Dev-Mode an  -> Sperrmeldung, kein Weiter
                     Dev-Mode aus -> Link auf stage1.html
                     nicht abfragbar -> Rückfrage am TV
/stage1.html         RootMyTV, unverändert
/stage2.html         RootMyTV, unverändert
/warning.html        RootMyTV, unverändert
/css /lib /img       Assets (Schrift lokal, kein Google-Fonts-CDN)
/files/              stage3.sh, jumpstart.sh, dummy, hbc 0.7.3 .ipk
/download/           manifestbro.zip + manifestbro-source.zip (AGPL-Quelle)
/assets/mbro/        telnetd, hbc.ipk, flipper — die drei Dateien, die manifestbro
                     sich hier holt (fester Pfad im Patch, siehe mbro/README-DEPLOY.md)
/licenses/           MIT (RootMyTV) + AGPL-3.0 (manifestbro)
/fonts/              Orbitron lokal (DSGVO + alter TV-Chromium)
```

`rootmytv-upstream-index.html` ist die Original-Startseite von RootMyTV — nur als Referenz,
wird nicht ausgeliefert (die eigene `index.html` liegt davor).

## Abweichungen vom Original (alles andere 1:1)

1. `css/common.css`: `@import` von fonts.googleapis.com ersetzt durch `/fonts/orbitron.css`
   (sonst geht bei jedem Seitenaufruf die Besucher-IP an Google).
2. `stage1.html`: `og:image` zeigt auf `/img/thumb.jpg` statt auf rootmy.tv.
3. Eigene `index.html` als Einstieg mit Risiko-Bestätigung.

## Deploy

```bash
rsync -a --delete ~/Gewerbe/lg-root/site/ smarty@hostinger:~/docker-host/root/app/
```

nginx: `root`, `try_files $uri $uri/ =404;`, `Cache-Control: no-cache` für `.html`,
`ipk`/`sh` als `application/octet-stream`. Traefik-Router davor, keine öffentlichen Ports.
Wildcard-DNS `*.smartys.tech` → 153.92.222.40 existiert.

## Test

```
curl -s -o /dev/null -w '%{http_code}\n' https://<domain>/stage1.html
curl -s -o /dev/null -w '%{http_code} %{size_download}\n' https://<domain>/files/org.webosbrew.hbchannel_0.7.3_all.ipk
```
Der `.ipk` muss mit ~1,7 MB ankommen — ein 404 hier heißt: Unterpfad statt Domain-Root.

## Stand der Methode

Empirisch am 13.12.2026: ein LG-Baujahr-2026-Gerät (webOS 11.x) ließ sich über
`rootmy.tv` im TV-Browser rooten, obwohl die Projektseite selbst „patched for years"
behauptet. Die Lücke ist also mindestens auf dieser Firmware wieder offen. Für Geräte,
bei denen es nicht läuft, liegt als Ausweichweg `~/Gewerbe/lg-root/mbro/` (manifestbro,
`GetMeNow`-Verwandtschaft) bereit.
