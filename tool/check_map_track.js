// Offline SDK contract check: fit immediately, then reconcile after map readiness.
const fs = require('fs');
const vm = require('vm');
const assert = require('assert/strict');
const html = fs.readFileSync('assets/maps/map.html', 'utf8');
let script, mapInstance;
const context = {setTimeout: () => 1, clearTimeout: () => {}, document: {
  body: {style: {}}, getElementById: () => ({style: {},clientWidth:320,clientHeight:300}),
  createElement: () => ({}), head: {appendChild: s => {script = s;}},
}, AMap: {
  Map: class {constructor(){mapInstance=this;this.handlers={};this.fits=0;this.moves=0;this.styles=0;}
    on(name,fn){(this.handlers[name]??=[]).push(fn);}
    off(name,fn){this.handlers[name]=(this.handlers[name]??[]).filter(item=>item!==fn); }
    setFitView(){this.fits++;}
    setZoomAndCenter(zoom,center){this.moves++;this.zoom=zoom;this.center=center;}
    setMapStyle(){this.styles++;}
  },
  Polyline: class {constructor(options){this.options=options;} setMap(){}},
}};
context.window = context;
vm.createContext(context);
for (const match of html.matchAll(/<script[^>]*>([\s\S]*?)<\/script>/g)) vm.runInContext(match[1], context);
context.initialize({dark:false,webKey:'test',securityJsCode:'test'},null);
script.onload();
context.setMapTheme(false);
assert.equal(mapInstance.styles,0,'unchanged theme must not reload map style');
context.showTrack([{lat:22,lon:114},{lat:23,lon:114.5}]);
assert.equal(mapInstance.moves,1,'track fitting must apply a projected viewport immediately');
assert.ok(mapInstance.zoom>=3 && mapInstance.zoom<=16);
assert.equal(mapInstance.fits,0,'projected bounds must avoid SDK setFitView');
for(const fn of mapInstance.handlers.complete)fn();
assert.equal(mapInstance.moves,2,'map completion must reconcile the track viewport');
assert.equal(mapInstance.fits,0);
context.setMapTheme(true);
assert.equal(mapInstance.styles,0,'the classic map style never changes');
console.log('PASS: map readiness and theme stability');
