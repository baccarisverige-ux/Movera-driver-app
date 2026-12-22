// L-PIN-TAP-IPHONE (job 20): the pin-tap page for real iPhone Safari.
// Serves the shared stand-in page (../driver_map_pin_page.js) over the REAL
// web/driver_map_camera.js on http://127.0.0.1:8765/. The page posts its
// counts every 200 ms; the XCUITest calls /mark?phase=<name> after each
// gesture, and the counts since the previous mark are that gesture's.
// /mark?phase=end writes the results, prints them, checks them as the
// Chromium test does (driver_map_pin_tap_test.dart) and stops the server
// with exit code 0 (all right) or 1.
//
// node serve.js <driver_map_camera.js> <results.json>
'use strict';
const fs = require('fs');
const http = require('http');
const {build} = require('../driver_map_pin_page.js');

const [layerPath, outPath] = process.argv.slice(2);
const reporter = `<script>
  setInterval(() => {
    const scale = window.visualViewport ? window.visualViewport.scale : 1;
    fetch('/seen', {method: 'POST', body: JSON.stringify(
        {...window.seen, pageScale: scale})}).catch(() => {});
  }, 200);
</script>`;
let page = '';

const zero = {google: 0, pinClicks: 0, moves: 0, zoom: 13, pageScale: 1};
let latest = {...zero};
let previous = {...zero};
const results = {};
const marks = [];

function since(before, now) {
  return {
    google: now.google - before.google,
    pinClicks: now.pinClicks - before.pinClicks,
    moves: now.moves - before.moves,
    zoomBefore: before.zoom,
    zoom: now.zoom,
    pageScaleBefore: before.pageScale,
    pageScale: now.pageScale,
  };
}

/// The same rules as the Chromium test, plus: Safari itself never zooms
/// the page (the map owns the gesture).
function check(r) {
  const faults = [];
  const want = (ok, what) => { if (!ok) faults.push(what); };
  const has = key => r[key] !== undefined;
  for (const key of ['pinTap', 'pinTwoTaps', 'pinDoubleTap', 'pinDrag',
    'mapDrag', 'pinPinch']) {
    want(has(key), `${key}: not measured`);
  }
  if (faults.length) return faults;
  want(r.pinTap.pinClicks === 1, 'pinTap: the pin gets one click');
  want(r.pinTap.moves === 0, 'pinTap: a tap on a pin moves nothing');
  want(r.pinTwoTaps.pinClicks === 2, 'pinTwoTaps: two clicks');
  want(r.pinTwoTaps.zoom === r.pinTwoTaps.zoomBefore,
      'pinTwoTaps: no map zoom');
  want(r.pinDoubleTap.pinClicks >= 1, 'pinDoubleTap: the pin gets a click');
  want(r.pinDoubleTap.zoom === r.pinDoubleTap.zoomBefore,
      'pinDoubleTap: no map zoom');
  want(r.pinDrag.pinClicks === 0, 'pinDrag: no click after a drag');
  want(r.pinDrag.moves > 0, 'pinDrag: the map moves');
  want(r.mapDrag.pinClicks === 0, 'mapDrag: no click');
  want(r.mapDrag.moves > 0, 'mapDrag: the map moves');
  want(r.pinPinch.pinClicks === 0, 'pinPinch: no click after a pinch');
  want(r.pinPinch.zoom - r.pinPinch.zoomBefore > 0.5, 'pinPinch: the map zooms');
  for (const [key, value] of Object.entries(r)) {
    want(value.google === 0, `${key}: Google saw the touch`);
    want(Math.abs(value.pageScale - 1) < 0.01,
        `${key}: Safari zoomed the page itself`);
  }
  return faults;
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://127.0.0.1');
  if (req.method === 'POST' && url.pathname === '/seen') {
    let body = '';
    req.on('data', chunk => { body += chunk; });
    req.on('end', () => {
      try { latest = {...zero, ...JSON.parse(body)}; } catch (_) {}
      res.end('ok');
    });
    return;
  }
  if (url.pathname === '/mark') {
    const phase = url.searchParams.get('phase') || '?';
    marks.push(`${new Date().toISOString()} ${phase}`);
    if (phase === 'start') {
      previous = {...latest};
    } else if (phase !== 'end') {
      results[phase] = since(previous, latest);
      previous = {...latest};
    }
    res.end(JSON.stringify(results[phase] || {}));
    if (phase === 'end') {
      const faults = check(results);
      const out = {results, faults, marks};
      fs.writeFileSync(outPath, JSON.stringify(out, null, 2));
      process.stdout.write(`${JSON.stringify(out, null, 2)}\n`);
      setTimeout(() => process.exit(faults.length ? 1 : 0), 100);
    }
    return;
  }
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.end(page);
});

if (require.main === module) {
  page = build(fs.readFileSync(layerPath, 'utf8'), {tail: reporter});
  server.listen(8765, '127.0.0.1', () => {
    process.stdout.write('serving http://127.0.0.1:8765/\n');
  });
}

module.exports = {check, since};
