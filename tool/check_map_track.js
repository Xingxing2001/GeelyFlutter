// Offline SDK contract check: fitting waits until the first map frame is ready.
const fs = require('fs');
const vm = require('vm');
const assert = require('assert/strict');
const html = fs.readFileSync('assets/maps/map.html', 'utf8');
let script, mapInstance;
const context = {setTimeout: () => 1, clearTimeout: () => {}, document: {
  body: {style: {}}, getElementById: () => ({style: {}}),
  createElement: () => ({}), head: {appendChild: s => {script = s;}},
}, AMap: {
  Map: class {constructor(){mapInstance=this;this.handlers={};this.fits=0;this.styles=0;}
    on(name,fn){(this.handlers[name]??=[]).push(fn);}
    off(name,fn){this.handlers[name]=(this.handlers[name]??[]).filter(item=>item!==fn); }
    setFitView(){this.fits++;}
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
assert.equal(mapInstance.fits,0,'track fitting must wait for a fully ready viewport');
for(const fn of mapInstance.handlers.complete)fn();
assert.equal(mapInstance.fits,1);
context.setMapTheme(true);
assert.equal(mapInstance.styles,0,'the classic map style never changes');
console.log('PASS: map readiness and theme stability');
