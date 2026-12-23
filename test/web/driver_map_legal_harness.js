// Plan job 18: runs web/driver_map_camera.js on a stand-in page and prints,
// as JSON, the places it gives to Google's logo and legal text (node only;
// driver_map_legal_browser.js looks at them in a real browser).
//
// node driver_map_legal_harness.js <driver_map_camera.js>
'use strict';
const fs = require('fs');
const vm = require('vm');

let textWidth = 260, found = true, sheetSwitch = 'on', broken = false;
const div = () => {
  const places = {};
  return {
    id: 'plugins.flutter.io/google_maps_1', isConnected: true, clientHeight: 800, clientWidth: 390,
    places,
    style: {
      setProperty(name, value) { if (broken) throw new Error('page'); places[name] = value; },
      removeProperty(name) { delete places[name]; },
    },
    addEventListener() {}, setAttribute() {}, remove() {},
    querySelector: () => found ? {closest: () => ({offsetWidth: textWidth})} : null,
    querySelectorAll: () => [],
  };
};
const context = {
  google: {maps: {
    Map: class { setOptions() {} moveCamera() {} addListener() { return {remove() {}}; }
      getRenderingType() { return 'RASTER'; } },
    OverlayView: class { setMap() {} }, Marker: class {}, Point: class {}, Size: class {},
    RenderingType: {VECTOR: 'VECTOR', RASTER: 'RASTER'}}},
  HTMLCanvasElement: class {}, queueMicrotask, setTimeout, clearTimeout,
  performance: {now: () => 0},
  document: {body: {}, querySelector: selector =>
    selector.includes('logo-with-sheet') ? {content: sheetSwitch} : null},
  MutationObserver: class { observe() {} disconnect() {} },
};
context.globalThis = context;
vm.runInNewContext(fs.readFileSync(process.argv[2], 'utf8'), context);
const map = div();
new context.google.maps.Map(map, {});
const place = (...a) => {
  context.driverMapCamera.legal(1, ...a);
  const p = map.places;
  return Object.keys(p).length === 0 ? null : {
    logo: [parseFloat(p['--movera-logo-x']), -parseFloat(p['--movera-logo-y'])],
    text: [-parseFloat(p['--movera-text-x']), -parseFloat(p['--movera-text-y'])],
  };
};
const out = {};
out.plain = place(300, 40, 10, 0, 0, 0);
out.buttonsLow = place(131, 40, 74, 0, 36, 198);
out.buttonsHigh = place(300, 40, 74, 0, 36, 198);
out.top = place(790, 40, 10, 0, 36, 0);
out.aside = place(300, 40, 10, 80, 36, 0);
textWidth = 350;
out.longText = place(300, 40, 10, 80, 36, 0);
found = false;
out.noText = place(300, 40, 10, 80, 36, 0);
out.noSheet = place(0, 40, 10, 80, 36, 198);
sheetSwitch = 'off';
out.off = place(300, 40, 10, 80, 36, 198);
sheetSwitch = 'on'; broken = true;
out.brokenPage = place(300, 40, 10, 80, 36, 198);
context.driverMapCamera.legal(99, 300, 40, 10, 80, 36, 198); // no such map
process.stdout.write(JSON.stringify(out));
process.exit(0);
