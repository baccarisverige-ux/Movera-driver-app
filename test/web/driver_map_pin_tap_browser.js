// L-WEB-ADJUST-TAP (driver web page): in a real browser with touch
// (Chromium, a phone-sized page with touch), a finger tap on a map pin must
// become the pin's click. web/driver_map_camera.js held every touch back
// (preventDefault on touchstart and touchend), so the browser never made the
// click. A drag on the map and a two-finger pinch must still move the map,
// and Google must still never see the touch.
//
// The page has a stand-in Google map (no key, no network): the real driver
// layer wraps it exactly as it wraps google.maps.Map. Touches are real
// browser touch events (DevTools Input.dispatchTouchEvent), so the browser
// decides by itself whether a click follows.
//
// node driver_map_pin_tap_browser.js <driver_map_camera.js>
// Prints JSON; exit code 3 when Playwright is not installed.
'use strict';
const fs = require('fs');

let chromium;
try {
  ({chromium} = require('playwright'));
} catch (_) {
  process.stdout.write(JSON.stringify({skipped: 'playwright is not installed'}));
  process.exit(3);
}

const [layerPath] = process.argv.slice(2);
const layer = fs.readFileSync(layerPath, 'utf8');

const page = `<!doctype html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;height:100%}#map{position:absolute;inset:0}
#pin{position:absolute;left:150px;top:300px;width:60px;height:60px;background:#c33}
#control{position:absolute;right:10px;top:10px;width:40px;height:40px}</style>
<script>
  // What Google saw (it must see no touch: the layer owns the gesture).
  window.seen = {google: 0, pinClicks: 0, moves: 0, zoom: 13};
  class LatLng { constructor(a, b) { this.a = a; this.b = b; }
    lat() { return this.a; } lng() { return this.b; } }
  class FakeMap {
    constructor(div, options) {
      this.div = div; this.options = options; this.zoom = 13; this.heading = 0;
      this.tilt = 0; this.center = new LatLng(59.33, 18.06);
      // Google's own listeners sit under the layer's capturing ones.
      for (const type of ['touchstart', 'touchmove', 'touchend']) {
        div.addEventListener(type, () => { window.seen.google++; });
      }
    }
    addListener() { return {remove() {}}; }
    setOptions(o) { this.options = {...this.options, ...o}; }
    getZoom() { return this.zoom; } getHeading() { return this.heading; }
    getTilt() { return this.tilt; } getCenter() { return this.center; }
    getRenderingType() { return 'RASTER'; } getProjection() { return null; }
    moveCamera(c) { window.seen.moves++; if (c.zoom != null) this.zoom = c.zoom;
      window.seen.zoom = this.zoom; }
    panBy() { window.seen.moves++; } panTo() { window.seen.moves++; }
    setCenter() {} setZoom(z) { this.zoom = z; } setHeading() {} setTilt() {}
  }
  class Point { constructor(x, y) { this.x = x; this.y = y; } }
  // A flat projection: one pixel is 0.0001 degree around the centre.
  const projection = {
    fromLatLngToContainerPixel: () => new Point(195, 422),
    fromContainerPixelToLatLng: p =>
      new LatLng(59.33 - (p.y - 422) * 1e-4, 18.06 + (p.x - 195) * 1e-4),
  };
  class OverlayView { setMap() {} getProjection() { return projection; } }
  window.google = {maps: {Map: FakeMap, OverlayView, Marker: class {},
    Circle: class {}, Point, Size: class {},
    RenderingType: {VECTOR: 'VECTOR', RASTER: 'RASTER'},
    event: {addListener() { return {remove() {}}; }, clearInstanceListeners() {}}}};
</script>
<script>${layer}</script>
</head><body>
<div id="plugins.flutter.io/google_maps_7"></div>
<script>
  const div = document.getElementById('plugins.flutter.io/google_maps_7');
  div.style.cssText = 'position:absolute;inset:0';
  new google.maps.Map(div, {center: {lat: 59.33, lng: 18.06}, zoom: 13});
  // A clickable marker of google_maps_flutter_web: a button to the page.
  const pin = document.createElement('div');
  pin.id = 'pin'; pin.setAttribute('role', 'button'); pin.tabIndex = 0;
  pin.addEventListener('click', () => { window.seen.pinClicks++; });
  div.appendChild(pin);
</script></body></html>`;

(async () => {
  const browser = await chromium.launch();
  try {
    const context = await browser.newContext({
      viewport: {width: 390, height: 844}, hasTouch: true, isMobile: true,
    });
    const tab = await context.newPage();
    await tab.setContent(page);
    const cdp = await context.newCDPSession(tab);
    const touch = (type, points) => cdp.send('Input.dispatchTouchEvent', {
      type, touchPoints: points.map(([x, y], id) => ({x, y, id})),
    });
    const settle = () => tab.waitForTimeout(400);
    const reset = () => tab.evaluate(() => {
      Object.assign(window.seen,
          {google: 0, pinClicks: 0, moves: 0, zoomBefore: window.seen.zoom});
    });
    const read = () => tab.evaluate(() => ({...window.seen}));
    const out = {};

    // One finger tap on the pin (a small tremble, as a real finger).
    await reset();
    await touch('touchStart', [[180, 330]]);
    await touch('touchMove', [[181, 331]]);
    await touch('touchEnd', []);
    await settle();
    out.pinTap = await read();

    // Two quick taps on the pin: two clicks, no double-tap zoom.
    await reset();
    for (let i = 0; i < 2; i++) {
      await touch('touchStart', [[180, 330]]);
      await touch('touchEnd', []);
      await tab.waitForTimeout(80);
    }
    await settle();
    out.pinTwoTaps = await read();

    // A drag that starts on the pin: the map moves, no click.
    await reset();
    await touch('touchStart', [[180, 330]]);
    for (let i = 1; i <= 6; i++) await touch('touchMove', [[180 + 12 * i, 330]]);
    await touch('touchEnd', []);
    await settle();
    out.pinDrag = await read();

    // A drag on the map away from the pin: as before, the map moves.
    await reset();
    await touch('touchStart', [[100, 600]]);
    for (let i = 1; i <= 6; i++) await touch('touchMove', [[100, 600 - 12 * i]]);
    await touch('touchEnd', []);
    await settle();
    out.mapDrag = await read();

    // A pinch that starts with a finger on the pin: the map zooms, no click.
    await reset();
    await touch('touchStart', [[180, 330]]);
    await touch('touchStart', [[180, 330], [260, 330]]);
    for (let i = 1; i <= 6; i++) {
      await touch('touchMove', [[180 - 10 * i, 330], [260 + 10 * i, 330]]);
    }
    await touch('touchEnd', []);
    await settle();
    out.pinPinch = await read();

    process.stdout.write(JSON.stringify(out));
  } finally {
    await browser.close();
  }
})().catch(error => {
  process.stderr.write(String(error && error.stack || error));
  process.exit(1);
});
