// The stand-in map page of the pin-tap tests: a fake google.maps (no key,
// no network) under the REAL web/driver_map_camera.js, and one clickable
// pin as google_maps_flutter_web makes it. Used by the Chromium test
// (driver_map_pin_tap_browser.js) and by the iPhone Safari job
// (safari_touch/serve.js), so both touch the very same page.
//
// build(layer, {tail}) returns the HTML; [tail] is extra script for the
// end of the body (the Safari job's reporter).
'use strict';

function build(layer, {tail = ''} = {}) {
  return `<!doctype html><html><head>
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
  pin.id = 'pin'; pin.setAttribute('role', 'button');
  pin.setAttribute('aria-label', 'pin'); pin.tabIndex = 0;
  pin.addEventListener('click', () => { window.seen.pinClicks++; });
  div.appendChild(pin);
</script>${tail}</body></html>`;
}

module.exports = {build};
