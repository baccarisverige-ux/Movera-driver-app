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

const page = require('./driver_map_pin_page.js').build(layer);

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
