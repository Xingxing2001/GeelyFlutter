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
    off() {}
    setMapStyle(style) { this.style = style; }
    setFeatures(features) { this.features = features; }
    setLayers(layers) { this.layers = layers; }
    setZoomAndCenter(zoom, point) { this.center = point; }
    setFitView() {}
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
}
console.log('PASS: shared map appearance, traffic toggles, preview gestures and tracks');
