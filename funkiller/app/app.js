/* Smartys LG Funk Killer — UI-Logik.
 *
 * Ausfuehrung laeuft ueber den Homebrew-Channel-Dienst:
 *   luna://org.webosbrew.hbchannel.service/exec  { command: "<sh-Befehl>" }   -> uid 0
 * Voraussetzung: Homebrew Channel installiert, TV gerootet (checkRoot == true).
 */
(function () {
  'use strict';

  var HBC = 'luna://org.webosbrew.hbchannel.service';
  var HELPER = '/home/root/lg-nospy/lg-nospy.sh';
  var BASEDIR = (function () {
    var p = location.pathname;
    return p.replace(/\/index\.html?$/i, '').replace(/\/$/, '');
  })();

  var logEl, stateEl, dotEl;

  function log(line, cls) {
    var span = document.createElement('div');
    if (cls) span.className = cls;
    span.textContent = line;
    logEl.appendChild(span);
    logEl.scrollTop = logEl.scrollHeight;
  }
  function logCmd(cmd) { log('$ ' + cmd, 'cmd'); }

  /* Luna-Aufruf. In einer normalen webOS-Web-App gibt es window.webOS.service
     nicht — dort laeuft alles ueber PalmServiceBridge. Jede Bridge muss bis zur
     Antwort referenziert bleiben, sonst verwirft der GC sie (alte Chromium-
     Staende) und die Antwort kommt nie an. */
  var bridges = [];

  function luna(url, params) {
    return new Promise(function (resolve, reject) {
      var target = url + '/' + params.method;
      var payload = JSON.stringify(params.parameters || {});

      if (typeof PalmServiceBridge === 'function') {
        var bridge = new PalmServiceBridge();
        var done = false;
        var finish = function (data) {
          if (done) return;
          done = true;
          try { if (bridge.cancel) bridge.cancel(); } catch (e) {}
          var i = bridges.indexOf(bridge);
          if (i >= 0) bridges.splice(i, 1);
          resolve(data || {});
        };
        bridge.onservicecallback = function (msg) {
          var data;
          try { data = JSON.parse(msg); } catch (e) { data = {}; }
          finish(data);
        };
        bridges.push(bridge);
        setTimeout(function () {
          if (!done) { done = true; reject(new Error('keine Antwort von ' + target)); }
        }, 120000);
        bridge.call(target, payload);
        return;
      }

      if (window.webOS && webOS.service && webOS.service.request) {
        return webOS.service.request(url, {
          method: params.method,
          parameters: params.parameters || {},
          onSuccess: resolve,
          onFailure: function (err) { reject(err || new Error('Luna-Aufruf fehlgeschlagen')); }
        });
      }

      reject(new Error('Luna-API nicht verfügbar (PalmServiceBridge fehlt)'));
    });
  }

  function exec(command) {
    logCmd(command);
    return luna(HBC, { method: 'exec', parameters: { command: command } })
      .then(function (res) {
        if (res && res.stdoutString) log(res.stdoutString.replace(/\s+$/, ''));
        if (res && res.stderrString) log(res.stderrString.replace(/\s+$/, ''), 'err');
        return res;
      });
  }

  function checkRoot() {
    return luna(HBC, { method: 'checkRoot', parameters: {} })
      .then(function (res) { return !!(res && res.returnValue); })
      .catch(function () { return false; });
  }

  /* Skript und Liste aus dem App-Verzeichnis nach /home/root/lg-nospy legen.
     Die Liste wird nur kopiert, wenn sie fehlt — sonst wuerde ein Update
     (per "aktualisieren") beim naechsten Start ueberschrieben. */
  var APPID = 'com.smartys.funkiller';

  /* Das App-Verzeichnis ist je nach webOS-Version file:// oder ein HTTP-Mount —
     location.pathname zeigt nicht immer dorthin. Deshalb alle bekannten Pfade
     durchprobieren und den nehmen, der die Nutzlast wirklich enthaelt. */
  function ensurePayload() {
    var cands = [
      BASEDIR,
      '/media/developer/apps/usr/palm/applications/' + APPID,
      '/media/cryptofs/apps/usr/palm/applications/' + APPID
    ];
    var probe = '';
    cands.forEach(function (d) { probe += '"' + d + '" '; });
    return exec(
      'set -- ' + probe + '; P=""; ' +
      'for d in "$@"; do if [ -f "$d/payload/lg-nospy.sh" ]; then P="$d"; break; fi; done; ' +
      '[ -n "$P" ] || { echo "payload nicht gefunden" >&2; exit 1; }; ' +
      'mkdir -p /home/root/lg-nospy; ' +
      'cp -f "$P/payload/lg-nospy.sh" /home/root/lg-nospy/lg-nospy.sh; ' +
      '[ -f /home/root/lg-nospy/lg-blocklist.hosts ] || cp -f "$P/payload/lg-blocklist.hosts" /home/root/lg-nospy/lg-blocklist.hosts; ' +
      'chmod +x /home/root/lg-nospy/lg-nospy.sh; echo "payload bereitgestellt aus $P"'
    );
  }

  function parseStatus(out) {
    var r = { count: null, hook: null };
    var m = out.match(/Blockade in \/etc\/hosts\s*:\s*(\d+)/);
    if (m) r.count = parseInt(m[1], 10);
    if (/Boot-Hook\s*:\s*installiert/.test(out)) r.hook = true;
    else if (/Boot-Hook\s*:\s*nicht installiert/.test(out)) r.hook = false;
    return r;
  }

  function paint(state, extra) {
    var on = state.count > 0 && state.hook;
    dotEl.className = 'dot ' + (on ? 'on' : 'off');
    stateEl.textContent = on ? 'Funk abgeschaltet' : (state.count > 0 ? 'Blockade ohne Boot-Schutz' : 'Funk aktiv');
    document.getElementById('fCount').textContent = state.count === null ? '–' : state.count + ' Domains';
    document.getElementById('fHook').textContent = state.hook === null ? '–' : (state.hook ? 'installiert' : 'fehlt');
    document.getElementById('fRoot').textContent = extra && extra.root ? 'ja (uid 0)' : 'nein';
    document.getElementById('fLast').textContent = new Date().toLocaleTimeString();
  }

  var busy = false;
  function run(fn) {
    if (busy) return;
    busy = true;
    setButtons(false);
    fn().catch(function (e) {
      log('FEHLER: ' + (e && (e.errorText || e.message) || e), 'err');
    }).then(function () {
      busy = false;
      setButtons(true);
    });
  }

  function setButtons(enabled) {
    ['btnOn', 'btnOff', 'btnUpdate', 'btnStatus'].forEach(function (id) {
      document.getElementById(id).disabled = !enabled;
    });
  }

  /* App verlassen. Die Fernbedienung schickt je nach webOS-Version 461
     (Zurueck) oder 27 (ESC). webOS.platformBack() ist der saubere Weg, sonst
     die App ueber den applicationManager schliessen. */
  function quit() {
    try {
      if (window.webOS && webOS.platformBack) { webOS.platformBack(); return; }
    } catch (e) {}
    if (typeof PalmServiceBridge === 'function') {
      try {
        var b = new PalmServiceBridge();
        b.call('luna://com.webos.applicationManager/close',
               JSON.stringify({ id: APPID }));
        bridges.push(b);
        return;
      } catch (e) {}
    }
    try { window.close(); } catch (e) {}
  }

  function refreshStatus() {
    return exec('sh ' + HELPER + ' status').then(function (res) {
      var state = parseStatus(res.stdoutString || '');
      return checkRoot().then(function (root) {
        paint(state, { root: root });
        return state;
      });
    });
  }

  document.addEventListener('DOMContentLoaded', function () {
    logEl = document.getElementById('log');
    stateEl = document.getElementById('stateText');
    dotEl = document.getElementById('dot');

    document.getElementById('btnOn').addEventListener('click', function () {
      run(function () { return ensurePayload().then(function () { return exec('sh ' + HELPER + ' on'); }).then(refreshStatus); });
    });

    document.getElementById('btnOff').addEventListener('click', function () {
      run(function () { return exec('sh ' + HELPER + ' off').then(refreshStatus); });
    });

    document.getElementById('btnUpdate').addEventListener('click', function () {
      run(function () { return exec('sh ' + HELPER + ' update').then(refreshStatus); });
    });

    document.getElementById('btnStatus').addEventListener('click', function () {
      run(refreshStatus);
    });

    /* Fernbedienung: hoch/runter zwischen den Knoepfen, OK loest aus (Standardverhalten) */
    document.getElementById('btnQuit').addEventListener('click', function () { quit(); });

    document.addEventListener('keydown', function (ev) {
      if (ev.keyCode === 461 || ev.keyCode === 27) { quit(); ev.preventDefault(); return; }
      var keys = ['btnOn', 'btnOff', 'btnUpdate', 'btnStatus', 'btnQuit'];
      var idx = keys.indexOf(document.activeElement && document.activeElement.id);
      if (ev.keyCode === 38) { // up
        document.getElementById(keys[(idx <= 0 ? keys.length - 1 : idx - 1)]).focus();
        ev.preventDefault();
      } else if (ev.keyCode === 40) { // down
        document.getElementById(keys[(idx + 1) % keys.length]).focus();
        ev.preventDefault();
      }
    });

    document.getElementById('btnStatus').focus();
    window.addEventListener('keydown', function (ev) {
      if (ev.keyCode === 461 || ev.keyCode === 27) { quit(); ev.preventDefault(); }
    }, true);

    /* Beim Start: Root pruefen, Payload bereitstellen, Status holen */
    run(function () {
      return checkRoot().then(function (root) {
        if (!root) {
          log('Kein Root über den Homebrew Channel — bitte im Homebrew Channel „Start Service" ausführen.', 'err');
          paint({ count: null, hook: null }, { root: false });
          throw new Error('ohne Root keine Änderung an /etc/hosts');
        }
        document.getElementById('fRoot').textContent = 'ja (uid 0)';
        return ensurePayload().then(refreshStatus);
      });
    });
  });
})();
