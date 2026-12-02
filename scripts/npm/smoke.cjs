const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(process.argv[2] ?? 'build/npm/openfl');
const openfl = require(root);
const { Event, EventDispatcher, Point, Timer } = openfl;
assert.equal(Point, require(path.join(root, 'lib/openfl/geom/Point')).default);
assert.equal(Point, openfl.geom.Point);
assert.equal(new Point(3, 4).length, 5);

class DerivedPoint extends Point {}
assert.equal(new DerivedPoint(3, 4).length, 5);

// Royale builds can invoke a superclass constructor using Function.call.
function RoyalePoint(x, y) {
  Point.call(this, x, y);
}
RoyalePoint.prototype = Object.create(Point.prototype);
assert.equal(new RoyalePoint(3, 4).length, 5);

const dispatcher = new EventDispatcher();
let target;
dispatcher.addEventListener('ready', event => { target = event.target; });
dispatcher.dispatchEvent(new Event('ready'));
assert.equal(target, dispatcher);
assert.equal(new Timer(25).delay, 25);

const vector = new openfl.Vector(2, false);
assert(Array.isArray(vector));
assert.equal(vector.length, 2);
const matrix = new openfl.Matrix3D();
matrix.appendTranslation(5, 3, 2);
assert.equal(matrix.position.x, 5);
assert.equal(openfl.Utils3D.projectVector(matrix, new openfl.Vector3D(1, 2, 3)).x, 6);
assert.equal(openfl.EventPhase.AT_TARGET, 2);
assert.equal(new openfl.ProgressEvent('progress', false, false, 2, 5).bytesLoaded, 2);

for (const filename of ['dist/openfl.js', 'dist/openfl.min.js']) {
  const context = vm.createContext({});
  vm.runInContext(readFileSync(path.join(root, filename), 'utf8'), context);
  assert.equal(new context.openfl.geom.Point(3, 4).length, 5);
}
console.log('PASS npm module identity, global bundle, properties, events and subclassing');
