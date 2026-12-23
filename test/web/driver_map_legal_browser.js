// Plan job 18, driver web page: Google's logo and legal text stand over our
// sheet and move with it, by the page's own rule (web/index.html) and
// placeLegal in web/driver_map_camera.js. The page has stand-ins with the
// same build as Google's two elements (no key, no network).
//
// node driver_map_legal_browser.js <driver_map_camera.js> <index.html>
// Prints JSON. In a browser (Playwright) when there, for each of the ones
// installed: chromium and webkit.
'use strict';
const fs = require('fs');
const playwright = require('playwright');

const [layerPath, indexPath] = process.argv.slice(2);
const layer = fs.readFileSync(layerPath, 'utf8');
// The page's own styles, not a copy of them.
const styles = [...fs.readFileSync(indexPath, 'utf8')
  .matchAll(/<style>[\s\S]*?<\/style>/g)].map(m => m[0]).join('\n');

const google = {
  logo: '<div id="logo" style="margin:0 5px;z-index:1000000;position:absolute;left:0;bottom:0">' +
    '<a href="https://maps.google.com/maps?ll=59,18" style="display:inline">' +
    '<div style="width:66px;height:26px"><img alt="Google" style="position:absolute;left:0;top:0;' +
    'width:66px;height:26px"></div></a></div>',
  text: '<div id="text" style="display:inline-flex;position:absolute;right:0;bottom:0">' +
    '<div class="gmnoprint"><div class="gm-style-cc" style="height:14px;width:220px">Map data</div></div>' +
    '<div class="gm-style-cc" style="height:14px;width:40px"><a id="terms" href="https://www.google.com/terms">Terms</a></div></div>',
  // Google changed its page: neither rule finds these.
  other: '<div id="logo" style="position:absolute;left:0;bottom:0;width:66px;height:26px"></div>' +
    '<div id="text" style="position:absolute;right:0;bottom:0;width:260px;height:14px"></div>',
};
const page = (parts, off) => `<!doctype html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1">
${off ? '<meta name="movera-map-logo-with-sheet" content="off">' : ''}
${styles}
<script>
  class FakeMap {
    constructor(div) {
      div.innerHTML = '<div class="gm-style" style="position:absolute;inset:0"><div style="position:absolute;inset:0">' +
        '<div id="tiles" style="position:absolute;inset:0"></div>' + ${JSON.stringify(parts)} + '</div></div>';
    }
    setOptions() {} moveCamera() {} addListener() { return {remove() {}}; }
    getZoom() { return 13; } getHeading() { return 0; } getTilt() { return 0; }
    getRenderingType() { return 'RASTER'; }
  }
  window.google = {maps: {Map: FakeMap, Marker: class {}, Point: class {}, Size: class {},
    OverlayView: class { setMap() {} }, RenderingType: {VECTOR: 'VECTOR', RASTER: 'RASTER'},
    event: {clearInstanceListeners() {}}}};
</script></head><body><div id="plugins.flutter.io/google_maps_1"
  style="position:absolute;left:0;top:0;width:390px;height:800px"></div>
<script>${layer}</script>
<script>
  const div = document.getElementById('plugins.flutter.io/google_maps_1');
  new google.maps.Map(div, {});
  const box = id => { const r = document.getElementById(id).getBoundingClientRect();
    return {left: r.left, top: r.top, right: r.right, bottom: r.bottom}; };
  window.look = () => ({logo: box('logo'), text: box('text'), tiles: box('tiles')});
  window.dress = () => ['logo', 'text'].map(id => [...document.querySelectorAll('#' + id + ', #' + id + ' *')]
    .map(e => { const c = getComputedStyle(e);
      return [e.outerHTML.length, e.offsetWidth, e.offsetHeight, c.color, c.opacity, c.visibility,
        c.transform, c.scale, c.zIndex, c.display, e.href || ''].join('|'); }));
  window.place = (...a) => { driverMapCamera.legal(1, ...a); return look(); };
</script></body></html>`;

(async () => {
  const out = {};
  for (const name of ['chromium', 'webkit']) {
    if (!fs.existsSync(playwright[name].executablePath())) continue;
    const browser = await playwright[name].launch();
    const seen = out[name] = {};
    const open = async (parts, off) => {
      const tab = await browser.newPage({viewport: {width: 390, height: 800}});
      tab.on('pageerror', error => { (seen.errors ||= []).push(String(error)); });
      await tab.setContent(page(parts, off));
      return tab;
    };
    let tab = await open(google.logo + google.text);
    seen.before = await tab.evaluate(() => look());
    const dress = await tab.evaluate(() => dress());
    // up, top, left, right, above, floor
    seen.sheet = [];
    for (let up = 120; up <= 700; up += 20) {
      seen.sheet.push({up, ...await tab.evaluate(v => place(v, 40, 10, 0, 0, 0), up)});
    }
    seen.buttons = [];
    for (let up = 131; up <= 791; up += 20) {
      seen.buttons.push({up, ...await tab.evaluate(v => place(v, 40, 74, 80, 36, 198), up)});
    }
    seen.untouched = JSON.stringify(dress) === JSON.stringify(await tab.evaluate(() => dress()));
    seen.termsHit = await tab.evaluate(() => {
      place(300, 40, 10, 0, 0, 0);
      const r = document.getElementById('terms').getBoundingClientRect();
      return document.elementFromPoint(r.left + 3, r.top + 3)?.id;
    });
    // The map gets lower: they stay inside.
    seen.lower = await tab.evaluate(async () => {
      place(500, 40, 10, 0, 0, 0);
      div.style.height = '400px';
      await new Promise(r => setTimeout(r, 200));
      return look();
    });
    seen.noSheet = await tab.evaluate(() => { div.style.height = '800px'; return place(0, 0, 10, 0, 0, 0); });
    tab = await open(google.other);
    seen.changedBefore = await tab.evaluate(() => look());
    seen.changed = await tab.evaluate(() => place(300, 40, 10, 80, 36, 198));
    tab = await open(google.logo + google.text, true);
    seen.off = await tab.evaluate(() => place(300, 40, 10, 80, 36, 198));
    await browser.close();
  }
  process.stdout.write(JSON.stringify(out));
})().catch(error => { process.stderr.write(String(error?.stack)); process.exit(1); });
