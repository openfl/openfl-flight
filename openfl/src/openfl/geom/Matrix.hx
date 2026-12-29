package openfl.geom;

#if !flash
#if (flight >= "0.6.0")
import flight.Matrix as FlightMatrix;
import flight.Vector2 as FlightVector2;
import flight.Vector3 as FlightVector3;
import flight.Geometry.copyMatrixColumnFromVector3 as flightCopyMatrixColumnFromVector3;
import flight.Geometry.copyMatrixColumnToVector3 as flightCopyMatrixColumnToVector3;
import flight.Geometry.copyMatrixRowFromVector3 as flightCopyMatrixRowFromVector3;
import flight.Geometry.copyMatrixRowToVector3 as flightCopyMatrixRowToVector3;
import flight.Geometry.createMatrix as flightCreateMatrix;
import flight.Geometry.createVector2 as flightCreateVector2;
import flight.Geometry.createVector3 as flightCreateVector3;
import flight.Geometry.equalsMatrix as flightEqualsMatrix;
import flight.Geometry.freeMatrix as flightFreeMatrix;
import flight.Geometry.freeVector2 as flightFreeVector2;
import flight.Geometry.freeVector3 as flightFreeVector3;
import flight.Geometry.inverseMatrix as flightInverseMatrix;
import flight.Geometry.inverseMatrixTransformPoint as flightInverseMatrixTransformPoint;
import flight.Geometry.matrixTransformPoint as flightMatrixTransformPoint;
import flight.Geometry.matrixTransformVector as flightMatrixTransformVector;
import flight.Geometry.multiplyMatrix as flightMultiplyMatrix;
import flight.Geometry.rotateMatrix as flightRotateMatrix;
import flight.Geometry.scaleMatrix as flightScaleMatrix;
import flight.Geometry.setGradientTransformMatrix as flightSetGradientTransformMatrix;
import flight.Geometry.setTransformMatrix as flightSetTransformMatrix;
import flight.Geometry.translateMatrix as flightTranslateMatrix;
import flight.Geometry.translateMatrixByVectorXy as flightTranslateMatrixByVectorXy;
#else
import flight.Geometry;
#end

/**
	The Matrix class represents a transformation matrix that determines how to
	map points from one coordinate space to another. You can perform various
	graphical transformations on a display object by setting the properties of
	a Matrix object, applying that Matrix object to the `matrix` property of a
	Transform object, and then applying that Transform object as the
	`transform` property of the display object. These transformation functions
	include translation (_x_ and _y_ repositioning), rotation, scaling, and
	skewing.
	Together these types of transformations are known as _affine
	transformations_. Affine transformations preserve the straightness of
	lines while transforming, so that parallel lines stay parallel.

	To apply a transformation matrix to a display object, you create a
	Transform object, set its `matrix` property to the transformation matrix,
	and then set the `transform` property of the display object to the
	Transform object. Matrix objects are also used as parameters of some
	methods, such as the following:

	* The `draw()` method of a BitmapData object
	* The `beginBitmapFill()` method, `beginGradientFill()` method, or
	`lineGradientStyle()` method of a Graphics object

	A transformation matrix object is a 3 x 3 matrix with the following
	contents:

	![Matrix class properties in matrix notation](/images/matrix_props1.jpg)

	In traditional transformation matrixes, the `u`, `v`, and `w` properties
	provide extra capabilities. The Matrix class can only operate in
	two-dimensional space, so it always assumes that the property values `u`
	and `v` are 0.0, and that the property value `w` is 1.0. The effective
	values of the matrix are as follows:

	![Matrix class properties in matrix notation showing assumed values for u, v, and w](/images/matrix_props2.jpg)

	You can get and set the values of all six of the other properties in a
	Matrix object: `a`, `b`, `c`, `d`, `tx`, and `ty`.

	The Matrix class supports the four major types of transformations:
	translation, scaling, rotation, and skewing. You can set three of these
	transformations by using specialized methods, as described in the
	following table:

	| Transformation | Method | Matrix values | Display result | Description |
	| --- | --- | --- | --- | --- |
	| Translation (displacement) | `translate(tx, ty)` | ![Matrix notation of translate method parameters](/images/matrix_translate.jpg) | ![Illustration of translate method effects](/images/matrix_translate_image.jpg) | Moves the image `tx` pixels to the right and `ty` pixels down. |
	| Scaling | `scale(sx, sy)` | ![Matrix notation of scale method parameters](/images/matrix_scale.jpg) | ![Illustration of scale method effects](/images/matrix_scale_image.jpg) | Resizes the image, multiplying the location of each pixel by `sx` on the _x_ axis and `sy` on the _y_ axis. |
	| Rotation | `rotate(q)` | ![Matrix notation of rotate method properties](/images/matrix_rotate.jpg) | ![Illustration of rotate method effects](/images/matrix_rotate_image.jpg) | Rotates the image by an angle `q`, which is measured in radians. |
	| Skewing or shearing | None; must set the properties `b` and `c` | ![Matrix notation of skew function properties](/images/matrix_skew.jpg) | ![Illustration of skew function effects](/images/matrix_skew_image.jpg) | Progressively slides the image in a direction parallel to the _x_ or _y_ axis. The `b` property of the Matrix object represents the tangent of the skew angle along the _y_ axis; the `c` property of the Matrix object represents the tangent of the skew angle along the _x_ axis. |

	Each transformation function alters the current matrix properties so that
	you can effectively combine multiple transformations. To do this, you call
	more than one transformation function before applying the matrix to its
	display object target (by using the `transform` property of that display
	object).

	Use the `new Matrix()` constructor to create a Matrix object before you
	can call the methods of the Matrix object.

	@see [Working with geometry](https://books.openfl.org/openfl-developers-guide/working-with-geometry/)
	@see [Using Matrix objects](https://books.openfl.org/openfl-developers-guide/working-with-geometry/using-matrix-objects.html)
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Matrix
{
	@:noCompletion private static var __identity:Matrix = new Matrix();

	/**
		The value that affects the positioning of pixels along the _x_ axis
		when scaling or rotating an image.
	**/
	public var a:Float;

	/**
		The value that affects the positioning of pixels along the _y_ axis
		when rotating or skewing an image.
	**/
	public var b:Float;

	/**
		The value that affects the positioning of pixels along the _x_ axis
		when rotating or skewing an image.
	**/
	public var c:Float;

	/**
		The value that affects the positioning of pixels along the _y_ axis
		when scaling or rotating an image.
	**/
	public var d:Float;

	/**
		The distance by which to translate each point along the _x_ axis.
	**/
	public var tx:Float;

	/**
		The distance by which to translate each point along the _y_ axis.
	**/
	public var ty:Float;

	/**
		Creates a new Matrix object with the specified parameters. In matrix
		notation, the properties are organized like this:

		![Matrix class properties in matrix notation showing assumed values for u, v, and w](/images/matrix_props2.jpg)

		If you do not provide any parameters to the `new Matrix()`
		constructor, it creates an _identity matrix_ with the following
		values:

		| `a = 1` | `b = 0` |
		| `c = 0` | `d = 1` |
		| `tx = 0` | `ty = 0` |

		In matrix notation, the identity matrix looks like this:

		![Matrix class properties in matrix notation](/images/matrix_identity.jpg)

		@param a  The value that affects the positioning of pixels along the
				  _x_ axis when scaling or rotating an image.
		@param b  The value that affects the positioning of pixels along the
				  _y_ axis when rotating or skewing an image.
		@param c  The value that affects the positioning of pixels along the
				  _x_ axis when rotating or skewing an image.
		@param d  The value that affects the positioning of pixels along the
				  _y_ axis when scaling or rotating an image..
		@param tx The distance by which to translate each point along the _x_
				  axis.
		@param ty The distance by which to translate each point along the _y_
				  axis.
	**/
	public function new(a:Float = 1, b:Float = 0, c:Float = 0, d:Float = 1, tx:Float = 0, ty:Float = 0)
	{
		Geometry.setMatrix(this, a, b, c, d, tx, ty);
	}

	/**
		Returns a new Matrix object that is a clone of this matrix, with an exact
		copy of the contained object.

		@return A Matrix object.
	**/
	public function clone():Matrix
	{
		var output = new Matrix();
		Geometry.copyMatrix(output, this);
		return output;
	}

	/**
		Concatenates a matrix with the current matrix, effectively combining the
		geometric effects of the two. In mathematical terms, concatenating two
		matrixes is the same as combining them using matrix multiplication.

		For example, if matrix `m1` scales an object by a factor of
		four, and matrix `m2` rotates an object by 1.5707963267949
		radians(`Math.PI/2`), then `m1.concat(m2)`
		transforms `m1` into a matrix that scales an object by a factor
		of four and rotates the object by `Math.PI/2` radians.

		This method replaces the source matrix with the concatenated matrix. If
		you want to concatenate two matrixes without altering either of the two
		source matrixes, first copy the source matrix by using the
		`clone()` method, as shown in the Class Examples section.

		@param m The matrix to be concatenated to the source matrix.
	**/
	public function concat(m:Matrix):Void
	{
		if (m == this)
		{
			// OpenFL uses each updated column when the same matrix is both operands.
			var column = new Point(a, b);
			Geometry.matrixTransformVector(column, this, column);
			a = column.x;
			b = column.y;

			column.setTo(c, d);
			Geometry.matrixTransformVector(column, this, column);
			c = column.x;
			d = column.y;

			column.setTo(tx, ty);
			Geometry.matrixTransformPoint(column, this, column);
			tx = column.x;
			ty = column.y;
			return;
		}

		Geometry.multiplyMatrix(this, m, this);
	}

	/**
		Copies a Vector3D object into specific column of the calling Matrix3D object.

		@param	column	The column from which to copy the data from.
		@param	vector3D	The Vector3D object from which to copy the data.
	**/
	public function copyColumnFrom(column:Int, vector3D:Vector3D):Void
	{
		if (column > 2)
		{
			throw "Column " + column + " out of bounds (2)";
		}
		else
		{
			Geometry.copyMatrixColumnFromVector3(this, column < 0 ? 2 : column, vector3D);
		}
	}

	/**
		Copies specific column of the calling Matrix object into the Vector3D object. The
		`w` element of the Vector3D object will not be changed.

		@param	column	The column from which to copy the data from.
		@param	vector3D	The Vector3D object from which to copy the data.
	**/
	public function copyColumnTo(column:Int, vector3D:Vector3D):Void
	{
		if (column > 2)
		{
			throw "Column " + column + " out of bounds (2)";
		}
		else
		{
			Geometry.copyMatrixColumnToVector3(vector3D, column < 0 ? 2 : column, this);
		}
	}

	/**
		Copies all of the matrix data from the source Point object into the calling Matrix
		object.

		@param	sourceMatrix	The Matrix object from which to copy the data.
	**/
	public function copyFrom(sourceMatrix:Matrix):Void
	{
		Geometry.copyMatrix(this, sourceMatrix);
	}

	/**
		Copies a Vector3D object into specific row of the calling Matrix object.

		@param	row	The row from which to copy the data from.
		@param	vector3D	The Vector3D object from which to copy the data.
	**/
	public function copyRowFrom(row:Int, vector3D:Vector3D):Void
	{
		if (row > 2)
		{
			throw "Row " + row + " out of bounds (2)";
		}
		else if (row >= 0)
		{
			Geometry.copyMatrixRowFromVector3(this, row, vector3D);
		}
	}

	/**
		Copies specific row of the calling Matrix object into the Vector3D object. The `w`
		element of the Vector3D object will not be changed.

		@param	row	The row from which to copy the data from.
		@param	vector3D	The Vector3D object from which to copy the data.
	**/
	public function copyRowTo(row:Int, vector3D:Vector3D):Void
	{
		if (row > 2)
		{
			throw "Row " + row + " out of bounds (2)";
		}
		else
		{
			Geometry.copyMatrixRowToVector3(vector3D, row < 0 ? 2 : row, this);
		}
	}

	/**
		Includes parameters for scaling, rotation, and translation. When
		applied to a matrix it sets the matrix's values based on those
		parameters.
		Using the `createBox()` method lets you obtain the same matrix as you
		would if you applied the `identity()`, `rotate()`, `scale()`, and
		`translate()` methods in succession. For example,
		`mat1.createBox(2,2,Math.PI/4, 100, 100)` has the same effect as the
		following:

		```haxe
		import openfl.geom.Matrix;

		var mat1 = new Matrix();
		mat1.identity();
		mat1.rotate(Math.PI/4);
		mat1.scale(2,2);
		mat1.translate(10,20);
		```

		@param scaleX   The factor by which to scale horizontally.
		@param scaleY   The factor by which scale vertically.
		@param rotation The amount to rotate, in radians.
		@param tx       The number of pixels to translate (move) to the right
						along the _x_ axis.
		@param ty       The number of pixels to translate (move) down along
						the _y_ axis.
	**/
	public function createBox(scaleX:Float, scaleY:Float, rotation:Float = 0, tx:Float = 0, ty:Float = 0):Void
	{
		Geometry.setTransformMatrix(this, scaleX, scaleY, rotation, tx, ty);
	}

	/**
		Creates the specific style of matrix expected by the
		`beginGradientFill()` and `lineGradientStyle()` methods of the
		Graphics class. Width and height are scaled to a `scaleX`/`scaleY`
		pair and the `tx`/`ty` values are offset by half the width and height.

		For example, consider a gradient with the following characteristics:

		* `GradientType.LINEAR`
		* Two colors, green and blue, with the ratios array set to `[0, 255]`
		* `SpreadMethod.PAD`
		* `InterpolationMethod.LINEAR_RGB`

		The following illustrations show gradients in which the matrix was
		defined using the `createGradientBox()` method with different
		parameter settings:

		| `createGradientBox()` settings | Resulting gradient |
		| --- | --- |
		| `width = 25; height = 25; rotation = 0; tx = 0; ty = 0;` | ![resulting linear gradient](/images/createGradientBox-1.jpg) |
		| `width = 25; height = 25; rotation = 0; tx = 25; ty = 0;` | ![resulting linear gradient](/images/createGradientBox-2.jpg) |
		| `width = 50; height = 50; rotation = 0; tx = 0; ty = 0;` | ![resulting linear gradient](/images/createGradientBox-3.jpg) |
		| `width = 50; height = 50; rotation = Math.PI / 4; // 45 degrees tx = 0; ty = 0;` | ![resulting linear gradient](/images/createGradientBox-4.jpg) |

		@param width    The width of the gradient box.
		@param height   The height of the gradient box.
		@param rotation The amount to rotate, in radians.
		@param tx       The distance, in pixels, to translate to the right
						along the _x_ axis. This value is offset by half of
						the `width` parameter.
		@param ty       The distance, in pixels, to translate down along the
						_y_ axis. This value is offset by half of the `height`
						parameter.
	**/
	public function createGradientBox(width:Float, height:Float, rotation:Float = 0, tx:Float = 0, ty:Float = 0):Void
	{
		Geometry.setGradientTransformMatrix(this, width, height, rotation, tx, ty);
	}

	/**
		Given a point in the pretransform coordinate space, returns the
		coordinates of that point after the transformation occurs. Unlike the
		standard transformation applied using the `transformPoint()`
		method, the `deltaTransformPoint()` method's transformation
		does not consider the translation parameters `tx` and
		`ty`.

		@param point The point for which you want to get the result of the matrix
					 transformation.
		@return The point resulting from applying the matrix transformation.
	**/
	public function deltaTransformPoint(point:Point):Point
	{
		var output = new Point();
		Geometry.matrixTransformVector(output, this, point);
		return output;
	}

	/**
		Given a point in the pretransform coordinate space, returns the
		coordinates of that point after the transformation occurs. Unlike the
		standard transformation applied using the `transformPoint()`
		method, the `deltaTransformPoint()` method's transformation
		does not consider the translation parameters `tx` and
		`ty`.

		@param point The point for which you want to get the result of the matrix
					 transformation.
		@param output An optional point to be set with the output value and
					  returned, to avoid the runtime creating a new point object.
		@return The point resulting from applying the matrix transformation.
	**/
	public function deltaTransformPointToOutput(point:Point, output:Point):Point
	{
		if (output == null) output = new Point();
		Geometry.matrixTransformVector(output, this, point);
		return output;
	}

	@:dox(hide) @:noCompletion @SuppressWarnings("checkstyle:FieldDocComment") public function equals(matrix:Matrix):Bool
	{
		return matrix != null && Geometry.equalsMatrix(this, matrix);
	}

	/**
		Sets each matrix property to a value that causes a null
		transformation. An object transformed by applying an identity matrix
		will be identical to the original.
		After calling the `identity()` method, the resulting matrix has the
		following properties: `a`=1, `b`=0, `c`=0, `d`=1, `tx`=0, `ty`=0.

		In matrix notation, the identity matrix looks like this:

		![Matrix class properties in matrix notation](/images/matrix_identity.jpg)
	**/
	public function identity():Void
	{
		Geometry.setMatrixIdentity(this);
	}

	/**
		Performs the opposite transformation of the original matrix. You can apply
		an inverted matrix to an object to undo the transformation performed when
		applying the original matrix.

	**/
	public function invert():Matrix
	{
		Geometry.inverseMatrix(this, this);
		return this;
	}

	/**
		Applies a rotation transformation to the Matrix object.
		The `rotate()` method alters the `a`, `b`, `c`, and `d` properties of
		the Matrix object. In matrix notation, this is the same as
		concatenating the current matrix with the following:

		![Matrix notation of scale method parameters](/images/matrix_rotate.jpg)

		@param angle The rotation angle in radians.
	**/
	public function rotate(theta:Float):Void
	{
		Geometry.rotateMatrix(this, this, theta);
	}

	/**
		Applies a scaling transformation to the matrix. The _x_ axis is
		multiplied by `sx`, and the _y_ axis it is multiplied by `sy`.
		The `scale()` method alters the `a` and `d` properties of the Matrix
		object. In matrix notation, this is the same as concatenating the
		current matrix with the following matrix:

		![Matrix notation of scale method parameters](/images/matrix_scale.jpg)

		@param sx A multiplier used to scale the object along the _x_ axis.
		@param sy A multiplier used to scale the object along the _y_ axis.
	**/
	public function scale(sx:Float, sy:Float):Void
	{
		Geometry.scaleMatrix(this, this, sx, sy);
	}

	@:noCompletion private function setRotation(theta:Float, scale:Float = 1):Void
	{
		a = Math.cos(theta) * scale;
		c = Math.sin(theta) * scale;
		b = -c;
		d = a;

		// __cleanValues ();
	}

	/**
		Sets the members of Matrix to the specified values

		@param	aa	the values to set the matrix to.
		@param	ba
		@param	ca
		@param	da
		@param	txa
		@param	tya
	**/
	public function setTo(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		Geometry.setMatrix(this, a, b, c, d, tx, ty);
	}

	@SuppressWarnings("checkstyle:FieldDocComment")
	@:dox(hide) @:noCompletion public inline function to3DString(roundPixels:Bool = false):String
	{
		if (roundPixels)
		{
			return 'matrix3d($a, $b, 0, 0, $c, $d, 0, 0, 0, 0, 1, 0, ${Std.int(tx)}, ${Std.int(ty)}, 0, 1)';
		}
		else
		{
			return 'matrix3d($a, $b, 0, 0, $c, $d, 0, 0, 0, 0, 1, 0, $tx, $ty, 0, 1)';
		}
	}

	@SuppressWarnings("checkstyle:FieldDocComment")
	@:dox(hide) @:noCompletion public inline function toMozString():String
	{
		return 'matrix($a, $b, $c, $d, ${tx}px, ${ty}px)';
	}

	/**
		Returns a text value listing the properties of the Matrix object.

		@return A string containing the values of the properties of the Matrix
				object: `a`, `b`, `c`,
				`d`, `tx`, and `ty`.
	**/
	public function toString():String
	{
		return 'matrix($a, $b, $c, $d, $tx, $ty)';
	}

	/**
		Returns the result of applying the geometric transformation represented by
		the Matrix object to the specified point.

		@param point The point for which you want to get the result of the Matrix
					 transformation.
		@return The point resulting from applying the Matrix transformation.
	**/
	public function transformPoint(pos:Point):Point
	{
		var output = new Point();
		Geometry.matrixTransformPoint(output, this, pos);
		return output;
	}

	/**
		Returns the result of applying the geometric transformation represented by
		the Matrix object to the specified point.

		@param point The point for which you want to get the result of the Matrix
					 transformation.
		@param output An optional point to be set with the output value and
					  returned, to avoid the runtime creating a new point object.
		@return The point resulting from applying the Matrix transformation.
	**/
	public function transformPointToOutput(pos:Point, output:Point):Point
	{
		if (output == null) output = new Point();
		Geometry.matrixTransformPoint(output, this, pos);
		return output;
	}

	/**
		Translates the matrix along the _x_ and _y_ axes, as specified
		by the `dx` and `dy` parameters.

		@param dx The amount of movement along the _x_ axis to the right, in
				  pixels.
		@param dy The amount of movement down along the _y_ axis, in pixels.
	**/
	public function translate(dx:Float, dy:Float):Void
	{
		Geometry.translateMatrix(this, this, dx, dy);
	}

	@:noCompletion private inline function __cleanValues():Void
	{
		a = Math.round(a * 1000) / 1000;
		b = Math.round(b * 1000) / 1000;
		c = Math.round(c * 1000) / 1000;
		d = Math.round(d * 1000) / 1000;
		tx = Math.round(tx * 10) / 10;
		ty = Math.round(ty * 10) / 10;
	}

	@:noCompletion private inline function __transformInversePoint(point:Point):Void
	{
		Geometry.inverseMatrixTransformPoint(point, this, point);
	}

	@:noCompletion private inline function __transformInverseX(px:Float, py:Float):Float
	{
		var norm = a * d - b * c;

		if (norm == 0)
		{
			return -tx;
		}
		else
		{
			return (1.0 / norm) * (c * (ty - py) + d * (px - tx));
		}
	}

	@:noCompletion private inline function __transformInverseY(px:Float, py:Float):Float
	{
		var norm = a * d - b * c;

		if (norm == 0)
		{
			return -ty;
		}
		else
		{
			return (1.0 / norm) * (a * (py - ty) + b * (tx - px));
		}
	}

	@:noCompletion private inline function __transformPoint(point:Point):Void
	{
		Geometry.matrixTransformPoint(point, this, point);
	}

	@:noCompletion private inline function __transformX(px:Float, py:Float):Float
	{
		return px * a + py * c + tx;
	}

	@:noCompletion private inline function __transformY(px:Float, py:Float):Float
	{
		return px * b + py * d + ty;
	}

	@:noCompletion private inline function __translateTransformed(px:Float, py:Float):Void
	{
		Geometry.translateMatrixByVectorXY(this, this, px, py);
	}
}
#else
typedef Matrix = flash.geom.Matrix;
#end

#if (flight >= "0.6.0")
@:unreflective
private class Geometry
{
	public static inline function setMatrix(out:Matrix, a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		out.a = a; out.b = b; out.c = c; out.d = d; out.tx = tx; out.ty = ty;
	}

	public static inline function copyMatrix(out:Matrix, source:Matrix):Void
	{
		setMatrix(out, source.a, source.b, source.c, source.d, source.tx, source.ty);
	}

	public static inline function setMatrixIdentity(out:Matrix):Void
	{
		setMatrix(out, 1, 0, 0, 1, 0, 0);
	}

	private static function from(scope:NativeScope, source:Matrix):FlightMatrix
	{
		return scope.matrix(source.a, source.b, source.c, source.d, source.tx, source.ty);
	}

	private static function copyTo(out:Matrix, native:FlightMatrix):Void
	{
		setMatrix(out, native.a, native.b, native.c, native.d, native.tx, native.ty);
	}

	// The scope's manual open and close below take no closure, as these run per sprite per frame (Flixel). Nothing
	// between them may throw, or the scope's marks would stay pushed and every later call on the thread would take a
	// fresh native slot: operands are read before open, the result after close.
	private static function update(out:Matrix, source:Matrix, operation:Int, x:Float = 0, y:Float = 0):Void
	{
		if (operation < 0 || operation > 3) throw "Invalid native Matrix operation";
		var sa = source.a; var sb = source.b; var sc = source.c; var sd = source.d; var stx = source.tx; var sty = source.ty;
		var scope = NativeScope.open();
		var native = scope.matrix(sa, sb, sc, sd, stx, sty);
		var nativeOut = scope.matrix(sa, sb, sc, sd, stx, sty);
		switch (operation)
		{
			case 0: flightRotateMatrix(nativeOut, native, x);
			case 1: flightScaleMatrix(nativeOut, native, x, y);
			case 2: flightTranslateMatrix(nativeOut, native, x, y);
			default: flightTranslateMatrixByVectorXy(nativeOut, native, x, y);
		}
		var ra = nativeOut.a; var rb = nativeOut.b; var rc = nativeOut.c; var rd = nativeOut.d; var rtx = nativeOut.tx; var rty = nativeOut.ty;
		scope.close();
		setMatrix(out, ra, rb, rc, rd, rtx, rty);
	}

	public static function multiplyMatrix(out:Matrix, a:Matrix, b:Matrix):Void
	{
		// Snapshot both Haxe operands before opening the scope or mutating the output (see update).
		var aa = a.a; var ab = a.b; var ac = a.c; var ad = a.d; var atx = a.tx; var aty = a.ty;
		var ba = b.a; var bb = b.b; var bc = b.c; var bd = b.d; var btx = b.tx; var bty = b.ty;
		var scope = NativeScope.open();
		var nativeA = scope.matrix(aa, ab, ac, ad, atx, aty);
		var nativeB = scope.matrix(ba, bb, bc, bd, btx, bty);
		var nativeOut = scope.matrix(1, 0, 0, 1, 0, 0);
		flightMultiplyMatrix(nativeOut, nativeA, nativeB);
		var ra = nativeOut.a; var rb = nativeOut.b; var rc = nativeOut.c; var rd = nativeOut.d; var rtx = nativeOut.tx; var rty = nativeOut.ty;
		scope.close();
		setMatrix(out, ra, rb, rc, rd, rtx, rty);
	}

	public static function equalsMatrix(a:Matrix, b:Matrix):Bool
	{
		return NativeScope.run(function(scope) {
			var aa = a.a; var ab = a.b; var ac = a.c; var ad = a.d; var atx = a.tx; var aty = a.ty;
			var ba = b.a; var bb = b.b; var bc = b.c; var bd = b.d; var btx = b.tx; var bty = b.ty;
			var nativeA = scope.matrix(aa, ab, ac, ad, atx, aty);
			var nativeB = scope.matrix(ba, bb, bc, bd, btx, bty);
			var result = flightEqualsMatrix(nativeA, nativeB, true);
			return result;
		});
	}

	public static function inverseMatrix(out:Matrix, source:Matrix):Bool
	{
		// Operands before open, the result after close (see update)
		var sa = source.a; var sb = source.b; var sc = source.c; var sd = source.d; var stx = source.tx; var sty = source.ty;
		var scope = NativeScope.open();
		var native = scope.matrix(sa, sb, sc, sd, stx, sty);
		var nativeOut = scope.matrix(sa, sb, sc, sd, stx, sty);
		var result = flightInverseMatrix(nativeOut, native);
		var ra = nativeOut.a; var rb = nativeOut.b; var rc = nativeOut.c; var rd = nativeOut.d; var rtx = nativeOut.tx; var rty = nativeOut.ty;
		scope.close();
		setMatrix(out, ra, rb, rc, rd, rtx, rty);
		return result;
	}

	public static function rotateMatrix(out:Matrix, source:Matrix, angle:Float):Void
	{
		update(out, source, 0, angle);
	}

	public static function scaleMatrix(out:Matrix, source:Matrix, x:Float, y:Float):Void
	{
		update(out, source, 1, x, y);
	}

	public static function translateMatrix(out:Matrix, source:Matrix, x:Float, y:Float):Void
	{
		update(out, source, 2, x, y);
	}

	public static function translateMatrixByVectorXY(out:Matrix, source:Matrix, x:Float, y:Float):Void
	{
		update(out, source, 3, x, y);
	}

	public static function setTransformMatrix(out:Matrix, sx:Float, sy:Float, angle:Float, x:Float, y:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = scope.matrix(1, 0, 0, 1, 0, 0);
			flightSetTransformMatrix(native, sx, sy, angle, x, y);
			copyTo(out, native);
			return 0;
		});
	}

	public static function setGradientTransformMatrix(out:Matrix, width:Float, height:Float, angle:Float, x:Float, y:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = scope.matrix(1, 0, 0, 1, 0, 0);
			flightSetGradientTransformMatrix(native, width, height, angle, x, y);
			copyTo(out, native);
			return 0;
		});
	}

	private static function transform(out:Point, matrix:Matrix, source:Point,
		operation:Int):Void
	{
		NativeScope.run(function(scope) {
			var x = source.x; var y = source.y;
			var nativeMatrix = from(scope, matrix);
			var nativePoint = scope.vector2(x, y);
			var nativeOut = scope.vector2(0, 0);
			switch (operation)
			{
				case 0: flightMatrixTransformPoint(nativeOut, nativeMatrix, nativePoint);
				case 1: flightMatrixTransformVector(nativeOut, nativeMatrix, nativePoint);
				case 2: flightInverseMatrixTransformPoint(nativeOut, nativeMatrix, nativePoint);
				default: throw "Invalid native Matrix point operation";
			}
			out.x = nativeOut.x;
			out.y = nativeOut.y;
			return 0;
		});
	}

	public static function matrixTransformPoint(out:Point, matrix:Matrix, source:Point):Void
	{
		transform(out, matrix, source, 0);
	}

	public static function matrixTransformVector(out:Point, matrix:Matrix, source:Point):Void
	{
		transform(out, matrix, source, 1);
	}

	public static function inverseMatrixTransformPoint(out:Point, matrix:Matrix, source:Point):Void
	{
		transform(out, matrix, source, 2);
	}

	private static function copyFromVector(matrix:Matrix, index:Int, source:Vector3D,
		column:Bool):Void
	{
		NativeScope.run(function(scope) {
			var x = source.x; var y = source.y; var z = source.z;
			var nativeMatrix = from(scope, matrix);
			var nativeVector = scope.vector3(x, y, z);
			if (column) flightCopyMatrixColumnFromVector3(nativeMatrix, index, nativeVector);
			else flightCopyMatrixRowFromVector3(nativeMatrix, index, nativeVector);
			copyTo(matrix, nativeMatrix);
			return 0;
		});
	}

	private static function copyToVector(out:Vector3D, index:Int, source:Matrix,
		column:Bool):Void
	{
		NativeScope.run(function(scope) {
			var nativeMatrix = from(scope, source);
			var nativeVector = scope.vector3(0, 0, 0);
			if (column) flightCopyMatrixColumnToVector3(nativeVector, index, nativeMatrix);
			else flightCopyMatrixRowToVector3(nativeVector, index, nativeMatrix);
			out.x = nativeVector.x; out.y = nativeVector.y; out.z = nativeVector.z;
			return 0;
		});
	}

	public static function copyMatrixColumnFromVector3(matrix:Matrix, index:Int, source:Vector3D):Void
	{
		copyFromVector(matrix, index, source, true);
	}

	public static function copyMatrixRowFromVector3(matrix:Matrix, index:Int, source:Vector3D):Void
	{
		copyFromVector(matrix, index, source, false);
	}

	public static function copyMatrixColumnToVector3(out:Vector3D, index:Int, matrix:Matrix):Void
	{
		copyToVector(out, index, matrix, true);
	}

	public static function copyMatrixRowToVector3(out:Vector3D, index:Int, matrix:Matrix):Void
	{
		copyToVector(out, index, matrix, false);
	}
}

private typedef NativeScope = openfl.geom._internal.FlightGeometryScope;
#end
