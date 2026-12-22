// L-WEB-ADJUST-TAP, without a browser (node only, so it runs in CI): the
// real driver layer over a fake page. A finger that starts on a pin is let
// to the browser for its click (neither its start nor its end is held back);
// a drag or a second finger stays the map's; Google never sees the touch.
// The same in a real touch browser: driver_map_pin_tap_browser.js.
// Same checks as the rider's test/web/rider_map_camera_harness.js.
//
// node driver_map_pin_tap_harness.js <driver_map_camera.js>
'use strict';
const fs = require('fs');
const vm = require('vm');

const [layerPath] = process.argv.slice(2);
let now = 0;
const listeners = {};
const div = {
  id: 'plugins.flutter.io/google_maps_5', style: {}, isConnected: true,
  clientWidth: 390, clientHeight: 844, children: [],
  addEventListener(type, fn) { (listeners[type] ||= []).push(fn); },
  appendChild() {}, remove() {}, setAttribute() {}, contains: () => true,
  getBoundingClientRect: () => ({left: 0, top: 0}),
  querySelector: () => null, querySelectorAll: () => [], replaceChildren() {},
};
class LatLng {
  constructor(a, b) { this.a = a; this.b = b; }
  lat() { return this.a; } lng() { return this.b; }
}
class Point { constructor(x, y) { this.x = x; this.y = y; } }
let map;
class FakeMap {
  constructor() { map = this; this.zoom = 13; this.moves = 0; }
  addListener() { return {remove() {}}; }
  setOptions() {} getHeading() { return 0; } getTilt() { return 0; }
  getZoom() { return this.zoom; } getCenter() { return new LatLng(59.33, 18.06); }
  getRenderingType() { return 'RASTER'; }
  moveCamera(c) { this.moves++; if (c.zoom != null) this.zoom = c.zoom; }
  panBy() { this.moves++; }
}
const projection = {
  fromLatLngToContainerPixel: () => new Point(195, 422),
  fromContainerPixelToLatLng: p => new LatLng(p.y, p.x),
};
class OverlayView { setMap() {} getProjection() { return projection; } }
const context = {
  google: {maps: {Map: FakeMap, OverlayView, Marker: class {}, Circle: class {},
    Point, Size: class {}, RenderingType: {VECTOR: 'VECTOR', RASTER: 'RASTER'},
    event: {addListener() { return {remove() {}}; }, clearInstanceListeners() {}}}},
  performance: {now: () => now},
  MutationObserver: class { observe() {} disconnect() {} },
  ResizeObserver: class { observe() {} unobserve() {} disconnect() {} },
  HTMLCanvasElement: class {}, queueMicrotask, console,
  document: {body: {}, querySelector: () => ({content: 'configured-vector-style'})},
  setTimeout, clearTimeout,
};
context.globalThis = context;
vm.createContext(context);
vm.runInContext(fs.readFileSync(layerPath, 'utf8'), context);
new context.google.maps.Map(div, {zoom: 13});

const onPin = {closest: q => (/role="button"/.test(q) ? {} : null)};
const onMap = {closest: () => null};
const byFinger = (target, steps) => {
  const seen = {prevented: [], stopped: 0, events: 0, zoomBefore: map.zoom};
  const at = (type, ...points) => (listeners[type] || []).forEach(l => {
    seen.events++;
    l({type, target,
      touches: points.map(([x, y]) => ({clientX: x, clientY: y})),
      preventDefault() { seen.prevented.push(type); },
      stopImmediatePropagation() { seen.stopped++; }});
  });
  const moves = map.moves;
  steps(at);
  now += 1000;
  return {...seen, moved: map.moves - moves, zoom: map.zoom};
};
const tap = at => {
  at('touchstart', [50, 50]); at('touchmove', [51, 51]); at('touchend');
  now += 80;
};
const out = {
  pinTap: byFinger(onPin, tap),
  pinTwoTaps: byFinger(onPin, at => { tap(at); tap(at); }),
  mapTap: byFinger(onMap, tap),
  pinDrag: byFinger(onPin, at => {
    at('touchstart', [50, 50]);
    for (let i = 1; i <= 5; i++) at('touchmove', [50 + 10 * i, 50]);
    at('touchend');
  }),
  pinTwoFingers: byFinger(onPin, at => {
    at('touchstart', [50, 50]);
    at('touchstart', [50, 50], [90, 50]);
    at('touchend', [50, 50]);
    at('touchend');
  }),
};
process.stdout.write(JSON.stringify(out));
