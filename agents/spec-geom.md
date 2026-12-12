# `openfl.geom` behavioral specification (OpenFL 9.5.2)

This is a source-level behavioral reference for OpenFL 9.5.2, not an API-signature inventory. The pinned library resolved locally to `/tmp/tmp.OcIrt2boMR/openfl/src/openfl/geom/`; behavior below follows executable source when comments disagree with it. Status is a second layer: `[x]` means the adapter preserves the contract, `[ ]` means it is missing, different, or still unclear. Open items carry an owner.

Unless an entry says otherwise, numeric arguments are neither clamped nor validated, exact floating-point equality is used, and `NaN`/infinity follow target arithmetic. All `ToOutput` methods reuse and return a non-null output object and allocate one when `output == null`.

## `Matrix`

The six public fields describe the affine map `x' = x*a + y*c + tx`, `y' = x*b + y*d + ty`.

- [x] `a`, `b`, `c`, `d`, `tx`, and `ty` are freely writable numbers. The constructor stores its six arguments verbatim; defaults are identity `(1, 0, 0, 1, 0, 0)`.
- [x] `clone()` returns a distinct matrix with all six values copied. `copyFrom(source)` overwrites all six values, and `setTo(...)` overwrites all six directly.
- [x] `identity()` resets all six values to `(1, 0, 0, 1, 0, 0)`.
- [x] `concat(m)` replaces the receiver using these exact OpenFL formulas: `a'=a*m.a+b*m.c`, `b'=a*m.b+b*m.d`, `c'=c*m.a+d*m.c`, `d'=c*m.b+d*m.d`, `tx'=tx*m.a+ty*m.c+m.tx`, `ty'=tx*m.b+ty*m.d+m.ty`. Thus `m` acts after the existing transform. The adapter obtains this order by passing `m` first and the receiver second to Flight's conventional matrix multiply, including for general skew/rotation cases.
- [x] `transformPoint(p)` applies the full affine map; `deltaTransformPoint(p)` applies only the linear `a,b,c,d` portion. `transformPointToOutput` and `deltaTransformPointToOutput` have the same arithmetic and support output aliasing.
- [x] `translate(dx,dy)` adds directly to `tx` and `ty`; it does not transform the delta by the existing basis.
- [x] `scale(sx,sy)` post-scales output coordinates: `a,c,tx` are multiplied by `sx`, while `b,d,ty` are multiplied by `sy`.
- [x] `rotate(theta)` takes radians and rotates the complete output, including translation: `(a,b)`, `(c,d)`, and `(tx,ty)` each use `x'=x*cos-y*sin`, `y'=x*sin+y*cos`.
- [x] `createBox(scaleX,scaleY,rotation,tx,ty)` replaces the matrix. At zero rotation it is `(scaleX,0,0,scaleY,tx,ty)`; otherwise `a=cos*scaleX`, `b=sin*scaleY`, `c=-sin*scaleX`, `d=cos*scaleY`.
- [x] `createGradientBox(width,height,rotation,tx,ty)` starts with `a=width/1638.4`, `d=height/1638.4`, rotates those axes when requested, and centers translation at `(tx+width/2, ty+height/2)`.
- [x] `invert()` mutates and returns the same object. For nonzero determinant `a*d-b*c`, it computes the affine inverse. For an exactly singular matrix it sets `a=b=c=d=0`, negates the old translation, and still returns the receiver rather than signaling failure.
- [x] `copyColumnFrom(0|1|2,v)` copies `(x,y)` into `(a,b)`, `(c,d)`, or `(tx,ty)`. `copyColumnTo` also sets output `z` to `0`, `0`, or `1` and preserves output `w`. An index greater than 2 throws a string; a negative index is treated as column 2.
- [x] `copyRowFrom(0|1,v)` copies `(x,y,z)` into `(a,c,tx)` or `(b,d,ty)`; row 2 is a no-op. A row greater than 2 throws, while a negative row is also a no-op. `copyRowTo(0|1)` performs the inverse mapping and any other row at or below 2 returns `(0,0,1)`; it preserves output `w`, and only values greater than 2 throw.
- [x] `equals(other)` is a hidden-but-public exact comparison of all six fields and returns false for null.
- [x] `toString()` is exactly `matrix(a, b, c, d, tx, ty)` using normal interpolation. Hidden string helpers emit CSS `matrix3d(...)`/Mozilla forms; the rounded `matrix3d` form truncates `tx` and `ty` with `Std.int`.

## `Point`

- [x] `x` and `y` are freely writable; the constructor defaults both to zero. Read-only `length` is `sqrt(x*x+y*y)` on every access.
- [x] `add(v)` and `subtract(v)` allocate coordinate-wise results without changing either input. `addToOutput` and `subtractToOutput` overwrite/return the supplied output.
- [x] `clone()` returns a distinct copy; `copyFrom(source)` and `setTo(x,y)` overwrite the receiver.
- [x] `distance(a,b)` is Euclidean distance and is symmetric.
- [x] `equals(other)` requires non-null and exact `x` and `y` equality.
- [x] `interpolate(pt1,pt2,f)` computes `pt2 + f*(pt1-pt2)`: `f=0` returns pt2's coordinates, `f=1` pt1's, and values outside `[0,1]` extrapolate. `interpolateToOutput` is identical.
- [x] `normalize(thickness)` leaves `(0,0)` unchanged; otherwise it scales the vector to the requested signed length. A negative thickness reverses direction.
- [x] `offset(dx,dy)` adds both deltas in place.
- [x] `polar(len,angle)` returns `(len*cos(angle), len*sin(angle))`, with angle in radians; `polarToOutput` is identical.
- [x] `toString()` is exactly `(x=value, y=value)`.

## `Rectangle`

- [x] `x`, `y`, `width`, and `height` are freely writable and default to zero. `clone`, `copyFrom`, and `setTo` copy or replace all four values exactly.
- [x] `left`/`top` read `x`/`y`. Setting either moves that edge while preserving the old opposite edge by adjusting width/height. `right=x+width` and `bottom=y+height`; setting either changes only width/height relative to the unchanged origin.
- [x] `topLeft` and `bottomRight` getters allocate new Points. Setting `topLeft` changes only `x,y`; setting `bottomRight` changes `width,height` relative to the origin. The internal setter returns a clone, so the rectangle never retains either Point.
- [x] `size` gets a new `(width,height)` Point and setting it copies both components; the input Point is not retained.
- [x] `contains(px,py)` and `containsPoint(p)` use a half-open region: left/top inclusive, right/bottom exclusive. Non-positive receiver dimensions cannot contain a point.
- [x] `containsRect(r)` normally permits coincident edges (`>=`/`<=`). When `r.width<=0` or `r.height<=0`, all four edges must be strictly inside the receiver; this is source behavior even though such a rectangle is empty. Negative receiver dimensions are not normalized.
- [x] `intersection(r)` returns the overlapping half-open region and returns canonical `(0,0,0,0)` when either axis only touches or is disjoint. `intersectionToOutput` overwrites and returns its output with the same rule. Neither rectangle is normalized first, so negative dimensions follow the raw edge arithmetic.
- [x] `intersects(r)` requires strictly positive overlap on both axes; edge touching is false.
- [x] `union(r)` treats a rectangle as empty only when width **equals** zero or height **equals** zero (not when negative). If the receiver is empty it returns `r.clone`; if `r` is empty it returns `clone`; otherwise it encloses raw left/right/top/bottom edges. `unionToOutput` has the same rules.
- [x] `inflate(dx,dy)` subtracts the deltas from the origin and adds twice each delta to size; negative deltas shrink and can create negative size. `inflatePoint` delegates component-wise.
- [x] `offset(dx,dy)` and `offsetPoint(p)` move only the origin.
- [x] `isEmpty()` is true when `width<=0 || height<=0`. `setEmpty()` canonicalizes all four fields to zero.
- [x] `equals(other)` is true for the same object, otherwise requires non-null and exact equality of all four fields.
- [x] `toString()` is exactly `(x=value, y=value, width=value, height=value)`.

## `Vector3D`

- [x] `x`, `y`, `z`, and `w` are freely writable and default to zero. `length`/`lengthSquared` use only `x,y,z`.
- [x] `X_AXIS`, `Y_AXIS`, and `Z_AXIS` return a new unit vector on every access, with `w=0`.
- [x] `clone()` copies all four components. `copyFrom(source)` and `setTo(x,y,z)` copy only `x,y,z`, deliberately preserving the receiver's existing `w`.
- [x] `add`, `subtract`, `incrementBy`, `decrementBy`, `addToOutput`, and `subtractToOutput` operate only on `x,y,z`; newly allocated results have `w=0`, while output/in-place forms preserve existing `w`.
- [x] `distance(a,b)` is three-dimensional Euclidean distance and ignores `w`.
- [x] `dotProduct(a)` uses `x,y,z`. `crossProduct(a)` is the right-handed `this × a`: `(y*az-z*ay, z*ax-x*az, x*ay-y*ax)` and forces result `w=1`; `crossProductToOutput` does the same.
- [x] `angleBetween(a,b)` computes `acos(dot/(|a||b|))`, but divides by each length only when that length is nonzero and does not clamp the ratio. A zero vector paired with any vector therefore yields `acos(0) = π/2`; rounding can produce `NaN` outside `[-1,1]`.
- [x] `equals(other,allFour=false)` compares `x,y,z` exactly and optionally `w`; it does not null-check. `nearEquals` uses strict `< tolerance` per component, optionally including `w`, so equality with tolerance zero is false.
- [x] `negate()` and `scaleBy(s)` mutate only `x,y,z`; `w` is preserved.
- [x] `normalize()` returns the original three-dimensional length, divides `x,y,z` only when it is nonzero, and preserves `w`. A zero vector remains unchanged and returns zero.
- [x] `project()` divides `x,y,z` by `w` without a zero guard and leaves `w` unchanged.
- [x] `toString()` is `Vector3D(x, y, z)` and omits `w`.

## `Matrix3D`

### Storage, copying, and addressing

- [x] `rawData` is a directly writable Vector in column-major layout: indices `0..3` are column 0 and translation is at `12,13,14`. Despite its comment, assigning a short or singular Vector is not validated. The constructor copies an input only when its length is exactly 16; null or any other length produces identity.
- [x] `determinant` evaluates the full 4×4 determinant on each access. `position` gets a new `(rawData[12],rawData[13],rawData[14],0)` and its setter changes only those three slots.
- [x] `copyFrom` and `copyToMatrix3D` replace the destination's Vector with
  an independent copy of any length. `clone()` passes a copy through the
  constructor, so a malformed-length source yields identity. The Matrix3D
  fixture covers both Vector identity and malformed lengths.
- [x] `copyColumnFrom/To(0..3)` copy all four Vector3D components to/from the corresponding contiguous column. Invalid signed columns silently do nothing. `copyRowFrom/To(0..3)` use indices `row,row+4,row+8,row+12`; invalid rows silently do nothing.
- [x] `copyRawDataFrom(v,index,transpose)` copies `v.length-index` values into `rawData` starting at destination zero; it does not cap at 16 and leaves uncopied receiver elements intact. With transpose true it transposes the receiver before the partial copy and transposes it back afterward.
- [x] `copyRawDataTo(v,index,transpose)` writes every element of the receiver's current `rawData.length` starting at the destination index, extending the destination as needed. With transpose true it temporarily transposes the receiver, writes, then restores it.
- [x] `identity()` replaces `rawData` with a new 16-element Vector.
  The Matrix3D fixture checks values in both the old and new Vectors.
- [x] `transpose()` swaps rows and columns in place, including translation/projective slots.

### Multiplication and incremental transforms

- [x] `append(lhs)` computes `this = lhs * this`; the appended transform acts in world/output space after the existing transform. `prepend(rhs)` computes `this = this * rhs`; the prepended transform acts in object/input space. The order is intentionally noncommutative.
- [x] `appendTranslation(x,y,z)` is a source shortcut that adds directly to indices `12..14`; it does not perform a full matrix multiply for projective matrices. `prependTranslation` multiplies by a normal translation matrix on the right.
- [x] `appendScale` left-multiplies a diagonal scale; `prependScale` right-multiplies it.
- [x] `appendRotation` and `prependRotation` take degrees, normalize a nonzero axis, build an axis-angle matrix, optionally rotate around `pivotPoint`, and multiply on the corresponding side. A zero-length axis produces a matrix whose 3×3 basis is all zero (not identity), collapsing the spatial transform; the adapter explicitly preserves this oddity.
- [x] Hidden public `create2D(x,y,scale,rotationDegrees)` returns raw columns `[cos*scale,-sin*scale,0,0]`, `[sin*scale,cos*scale,0,0]`, `[0,0,1,0]`, `[x,y,0,1]`. `createABCD(a,b,c,d,tx,ty)` embeds those six values as `[a,b,0,0,c,d,0,0,0,0,1,0,tx,ty,0,1]`.
- [x] Hidden public `createOrtho(x0,x1,y0,y1,zNear,zFar)` uses `sx=1/(x1-x0)`, `sy=1/(y1-y0)`, `sz=1/(zFar-zNear)`, diagonal `(2*sx,2*sy,-2*sz,1)`, and translation `(-(x0+x1)*sx, -(y0+y1)*sy, -(zNear+zFar)*sz)`. Zero extents divide by zero rather than throwing.

### Transformation and interpolation

- [x] `transformVector(v)` and `transformVectorToOutput` apply the full 4×4 matrix with implicit input `w=1`; result `w` is the fourth-row dot product. They do not use `v.w`. `deltaTransformVector(v)` and `deltaTransformVectorToOutput` use implicit input `w=0`, excluding ordinary translation but retaining projective fourth-row terms.
- [x] `transformVectors(vin,vout)` consumes complete triples only, transforms each with implicit `w=1`, and writes results at the same numeric indices in `vout`; one or two trailing input values are ignored.
- [x] Static `interpolate(a,b,percent)`, static `interpolateToOutput`, and mutating `interpolateTo` linearly interpolate each of the 16 raw elements. They do not decompose or use quaternions despite API prose, and percentages outside `[0,1]` extrapolate.
- [x] `invert()` accepts determinant magnitudes above `1e-11`. The
  [inversion fixture](../test/fixtures/geom/matrix3d-inversion.json)
  checks in-place results below Flight's cutoff, plus unchanged
  singular, threshold, and NaN inputs. It also checks that setting
  `position` preserves Float precision in unrelated raw data slots.

### Decomposition and orientation

- [x] `decompose(style)` returns `[translation, rotation, scale]`. Scale is the length of each of the first three columns; a negative 3×3 determinant makes `scale.z` negative. The basis is divided by those scales without zero guards.
- [x] Euler decomposition returns radians: `y=asin(-m[2])`, normally `x=atan2(m[6],m[10])`, `z=atan2(m[1],m[0])`; at exact `m[2]==±1`, `z=0` and `x=atan2(m[4],m[5])`.
- [x] Axis-angle decomposition stores the unit axis in `x,y,z` and angle `acos((trace-1)/2)` in `w`; a zero antisymmetric length yields a zero axis. Quaternion decomposition uses the trace/largest-diagonal branches and returns the quaternion in all four fields.
- [x] `decomposeToOutput(style,output)` has the same numbers and allocates missing vectors. Executable source reuses `output[0]` for position, temporarily uses `output[1]` as scale and `output[2]` as rotation, then assigns the final order `[position,rotation,scale]`. Consequently caller-supplied rotation/scale objects exchange slots and roles; the adapter preserves this source quirk.
- [x] `recompose(components,style)` requires at least three entries and returns false without changing the receiver when any scale component is zero. Null components, scale, or rotation can throw despite the prose. Euler inputs are radians; axis-angle uses the supplied (not normalized) axis `xyz` plus angle `w`; any other style is treated as quaternion. For valid components the adapter preserves the formulas and returns true.
- [x] Successful `recompose` replaces `rawData` through `identity()`.
  The Matrix3D fixture checks that the old Vector retains its values.
- [x] Reflection decomposition is adapter-remapped from Flight's negative-X convention to OpenFL's negative-Z convention. This is local compatibility logic, not a remaining blocker.
- [x] `pointAt(pos,at,up)` preserves OpenFL 9.5.2's known-broken implementation. Defaults are `at=(0,0,-1)` and `up=(0,-1,0)`; it normalizes `dir=at-pos`, orthogonalizes `up`, chooses a fallback perpendicular if parallel, and writes basis values into columns while writing `pos` into indices `3,7,11` rather than normal translation slots. Degenerate `pos==at` produces a largely zero basis rather than throwing.

## `Transform`

- [x] Construction is tied to one DisplayObject and starts with an identity private ColorTransform, identity 2D-matrix mode, an identity `concatenatedColorTransform` object, and an empty `pixelBounds` object.
- [x] `matrix` returns a new clone of the DisplayObject's local affine matrix when 2D mode is active, otherwise null. Mutating the returned Matrix has no effect until assigned back.
- [x] Setting non-null `matrix` enables 2D mode, disables 3D mode, copies the six affine values to the DisplayObject, derives positive scale magnitudes and rotation in degrees, and marks its transform dirty. Setting null only disables 2D mode.
- [x] `matrix3D` returns null unless 3D mode is active; otherwise it constructs a fresh 4×4 embedding of the same 2D affine matrix. Setting non-null `matrix3D` enables 3D mode, disables 2D mode, and retains only raw slots `0,1,4,5,12,13`; all other 3D information is discarded. Setting null only disables 3D mode.
- [x] `concatenatedMatrix` returns a fresh clone of the current world affine transform in 2D mode and null in 3D mode. Parent order follows display ancestry; caller mutation cannot affect the DisplayObject.
- [x] `colorTransform` gets a deep value copy. A non-null assignment copies all eight fields, mirrors its `alphaMultiplier` into `displayObject.alpha`, and dirties rendering only when values differ. Assigning null reaches the copy path and fails rather than clearing the transform.
- [x] Chromium, SDL GLX/EGL, and Winit match the Flash appearance reference
  when a Bitmap and its parent apply RGB multipliers and offsets. The probes
  check a live parent change and the identity and ownership of the public
  `concatenatedColorTransform` object. [Flash reference](flight-gaps.md#flash-appearance-reference)
- [x] The same public Stage probes verify solid Graphics beside a Bitmap with
  the same local and ancestor transforms. They sample both after changing the
  ancestor's offset. [Flash reference](flight-gaps.md#flash-appearance-reference)
- [x] Public probes also exercise solid fills in Graphics that contain a
  gradient, including a live ancestor RGB offset update. Chromium covers
  the raster and mesh cases with `cacheAsBitmap` enabled.
- [x] `pixelBounds` is a read-only reference initialized to `(0,0,0,0)` and never updated by the 9.5.2 non-Flash implementation, even on-stage; callers can still mutate the returned Rectangle directly. The adapter preserves this source behavior.
- [x] The native `geom/transform` scenario compares the public API with a
  guarded desktop capture. It checks perspective centering against the live
  Stage and rounds trigonometric values to twelve decimal places before JSON
  serialization. Desktop renderer composition is covered by the Stage probes.
- [x] Matrix and ColorTransform assignment store values without retaining caller objects. The
  whole DisplayObject `transform` setter retains the destination wrapper and alpha. A 2D source
  copies local affine values and preserves the destination's matrix flags. A source without a 2D
  matrix clears the destination's 2D flag and preserves its affine values and 3D flag.
  The guarded assignment fixture also covers a cached destination with an alpha-only color change.

## `ColorTransform`

- [x] The public `redMultiplier`, `greenMultiplier`, `blueMultiplier`, and `alphaMultiplier` fields default to 1; `redOffset`, `greenOffset`, `blueOffset`, and `alphaOffset` default to 0. All eight are freely writable, with no clamping even for negative or greater-than-255 offsets.
- [x] `concat(second)` composes `second` after the receiver per channel: `offset = second.offset * oldMultiplier + oldOffset`, then `multiplier *= second.multiplier`. It mutates only the receiver.
- [x] `color` getter packs `Std.int(redOffset)<<16 | Std.int(greenOffset)<<8 | Std.int(blueOffset)` without independently masking the stored offsets. Setter extracts the low 24-bit RGB bytes into offsets, zeros the three RGB multipliers, and preserves both alpha fields; its returned value is the resulting getter value.
- [x] `toString()` lists all eight names and values in red/green/blue/alpha multiplier order followed by offsets.
- [x] Internal value operations used by DisplayObject are part of observable rendering: clone/copy include all eight fields; identity is multipliers 1 and offsets 0; exact equality can optionally ignore alphaMultiplier; identity detection can do the same; inversion maps nonzero multipliers to reciprocals, zero multipliers to 1, and negates offsets.
- [x] No component is clamped by the object itself. Pixel/render consumers perform any eventual channel clamping or offset normalization.

## `PerspectiveProjection`

- [x] Constructor state is `fieldOfView=0`, `focalLength=0`, and a newly allocated projection center at half the current Stage width/height (unit-test builds use `(0,0)`). It also owns one reusable identity Matrix3D.
- [x] Setting `fieldOfView` treats the input as degrees but stores radians (`degrees*π/180`) and exposes that radian value through the getter. It sets `focalLength = 250 / tan(storedRadians/2)` without range checks. Setting `focalLength` directly does not update `fieldOfView`.
- [x] `projectionCenter` is a freely replaceable Point reference. Its coordinates are not used in matrix construction; only nullness matters.
- [x] `toMatrix3D()` returns null when `projectionCenter` is null (or, only on Neko, when the private field-of-view storage is null). Otherwise it mutates and returns the same owned Matrix3D every call, setting only raw entries `0=focalLength`, `5=focalLength`, `11=1`, and `15=0`; untouched entries retain their prior values.
- [x] `toMatrix3DToOutput(output)` has the same null guard and four writes, allocates on null, and deliberately leaves every other pre-existing output entry untouched.
- [x] Flight has no focal-projection builder matching this contract, but the adapter retains the direct OpenFL raw-data implementation, so **Focal projection builder** is an upstream Flight gap rather than a current parity blocker.

## Remaining public package types

### `Orientation3D`

- [x] `AXIS_ANGLE`, `EULER_ANGLES`, and `QUATERNION` are `0,1,2` on non-JavaScript targets and the strings `axisAngle`, `eulerAngles`, `quaternion` on OpenFL JavaScript. Non-JS private conversions map those exact strings to the integer abstract and unknown strings to null.

### `Utils3D`

- [x] `projectVector(m,v)` transforms with implicit input `w=1`, then divides output `x,y,z` by the computed fourth component. Division by zero is unguarded. `projectVectorToOutput` reuses output and preserves its pre-existing `w`, matching source.
- [x] `projectVectors(m,verts,projectedVerts,uvts)` returns immediately unless `verts.length` is divisible by three. It appends projected x/y pairs, writes reciprocal-w at `uvts[i+2]` using the original triple index, and neither clears destination vectors nor writes projected z.
- [x] `pointTowards` is enclosed in `#if false` and is not part of the compiled 9.5.2 API.
