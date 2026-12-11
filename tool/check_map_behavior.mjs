import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';

const html = fs.readFileSync('assets/maps/map.html', 'utf8');
const script = html.match(/<script>([\s\S]*)<\/script>/)[1];
for (const interactive of [true, false]) {
  const layers = [];
  class Map {
    constructor(_, options) { this.options = options; this.events = {}; }
    on(name, fn) { this.events[name] = fn; }
    off(name, fn) { if (this.events[name] === fn) delete this.events[name]; }
    setMapStyle(style) { this.style = style; }
    setFeatures(features) { this.features = features; }
    setLayers(layers) { this.layers = layers; }
    setZoomAndCenter(zoom, point) { this.center = point; }
    setFitView(...args) { this.fit = args; this.fits = (this.fits ?? 0) + 1; }
  }
  class Layer {
    constructor(options) { this.options = options; layers.push(this); }
    setMap(map) { this.map = map; }
  }
  class Marker {
    constructor(options) { this.options = options; }
    setPosition(point) { this.position = point; }
    setMap(map) { this.map = map; }
  }
  class Polyline extends Marker {}
  const sandbox = {
    AMap: {Map, Marker, Polyline, Circle: Marker, TileLayer: Object.assign(Layer,{Traffic: Layer, Satellite: Layer, RoadNet: Layer})},
    document: {createElement: () => ({}), head: {appendChild: (tag) => tag.onload()}},
    setTimeout: () => 1, clearTimeout() {},
  };
  sandbox.window = sandbox;
  vm.createContext(sandbox);
  vm.runInContext(script, sandbox);
  sandbox.initialize({webKey: 'test',securityJsCode: 'test',dark:true,interactive},{lat:22.6,lon:113.9});
  const options = vm.runInContext('map.options',sandbox);
  assert.equal(options.dragEnable,interactive);
  assert.equal(options.touchZoom,interactive);
  assert.equal(options.mapStyle,'amap://styles/normal');
  assert.deepEqual(Array.from(options.features),['bg','road','point','building']);
  assert.equal(layers.length,0,'standard road colours must not be covered by traffic by default');
  assert.equal(options.viewMode,'2D');
  assert.equal(options.pitch,0);
  assert.equal(options.rotation,0);
  assert.equal(options.rotateEnable,false);
  assert.equal(options.pitchEnable,false);
  assert.equal(vm.runInContext('car.options.anchor',sandbox),'bottom-center');
  assert.ok(vm.runInContext('car.options.content',sandbox).includes('viewBox="0 0 36 48"'));
  sandbox.showTraffic(true);
  sandbox.showTraffic(true);
  assert.equal(layers.length,1,'reapplying traffic must not duplicate the layer');
  sandbox.showTraffic(false);
  assert.equal(layers[0].map,null);
  sandbox.showTraffic(true);
  assert.equal(layers.length,2);
  sandbox.setMapTheme(false);
  assert.equal(vm.runInContext('map.style',sandbox),'amap://styles/normal');
  sandbox.setMapTheme(true);
  assert.equal(vm.runInContext('map.style',sandbox),'amap://styles/normal','dark app chrome must retain the requested colour map');
  sandbox.satellite(true);
  sandbox.satellite(false);
  assert.ok(vm.runInContext('traffic.map',sandbox),'traffic remains attached when switching base layers');
  sandbox.showTrack([{lat:22.6,lon:113.9},{lat:22.61,lon:113.91}]);
  assert.equal(vm.runInContext('line.options.path.length',sandbox),2);
  assert.equal(vm.runInContext('line.options.isOutline',sandbox),true);
  assert.equal(vm.runInContext('map.fit[0][0]===line',sandbox),true,'fit only this route, not unrelated markers');
  assert.equal(vm.runInContext('map.fit[1]',sandbox),true);
  assert.deepEqual(Array.from(vm.runInContext('map.fit[2]',sandbox)),[36,36,36,36]);
  assert.equal(vm.runInContext('map.fit[3]',sandbox),16,'short routes must not zoom into individual buildings');
  const before = vm.runInContext('map.fits',sandbox);
  vm.runInContext('map.events.complete()',sandbox);
  assert.equal(vm.runInContext('map.fits',sandbox),before+1,'refit after map tiles become ready');
  vm.runInContext('map.events.resize()',sandbox);
  assert.equal(vm.runInContext('map.fits',sandbox),before+2,'refit when the viewport changes');
  sandbox.showTrack([]);
  assert.equal(vm.runInContext('line',sandbox),null);

}
console.log('PASS: shared map appearance, traffic toggles, preview gestures and tracks');
