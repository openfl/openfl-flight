package openfl.geom;

#if !flash
#if (flight >= "0.6.0")
import flight.Vector2 as FlightVector2;
import flight.Geometry.createVector2 as flightCreateVector2;
import flight.Geometry.freeVector2 as flightFreeVector2;
import flight.Geometry.addVector2 as flightAddVector2;
import flight.Geometry.subtractVector2 as flightSubtractVector2;
import flight.Geometry.interpolateVector2 as flightInterpolateVector2;
import flight.Geometry.equalsVector2 as flightEqualsVector2;
import flight.Geometry.getVector2Distance as flightGetVector2Distance;
import flight.Geometry.getVector2Length as flightGetVector2Length;
import flight.Geometry.scaleVector2ToLength as flightScaleVector2ToLength;
import flight.Geometry.offsetVector2 as flightOffsetVector2;
import flight.Geometry.setVector2FromPolar as flightSetVector2FromPolar;
#else
import flight.Geometry;
#end

/**
	The Point object represents a location in a two-dimensional coordinate
	system, where _x_ represents the horizontal axis and _y_
	represents the vertical axis.

	The following code creates a point at (0,0):

	Methods and properties of the following classes use Point objects:


	* BitmapData
	* DisplayObject
	* DisplayObjectContainer
	* DisplacementMapFilter
	* NativeWindow
	* Matrix
	* Rectangle


	You can use the `new Point()` constructor to create a Point
	object.

	@see [Working with geometry](https://books.openfl.org/openfl-developers-guide/working-with-geometry/)
	@see [Using Point objects](https://books.openfl.org/openfl-developers-guide/working-with-geometry/using-point-objects.html)
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Point
{
	/**
		The length of the line segment from (0,0) to this point.
	**/
	public var length(get, never):Float;

	/**
		The horizontal coordinate of the point. The default value is 0.
	**/
	public var x:Float;

	/**
		The vertical coordinate of the point. The default value is 0.
	**/
	public var y:Float;

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperty(Point.prototype, "length", {
			get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_length (); }")
		});
	}
	#end

	/**
		Creates a new point. If you pass no parameters to this method, a point is
		created at (0,0).

		@param x The horizontal coordinate.
		@param y The vertical coordinate.
	**/
	public function new(x:Float = 0, y:Float = 0)
	{
		Geometry.setVector2(this, x, y);
	}

	/**
		Adds the coordinates of another point to the coordinates of this point to
		create a new point.

		@param v The point to be added.
		@return The new point.
	**/
	public function add(v:Point):Point
	{
		var output = new Point();
		Geometry.addVector2(output, this, v);
		return output;
	}

	/**
		Adds the coordinates of another point to the coordinates of this point
		and sets them on the specified output point (or a new point, if null).

		@param v The point to be added.
		@param output An optional point to be used for the result of the operation.
		@return The new point (or the object passed in as the output parameter, if not null).
	**/
	public function addToOutput(v:Point, output:Point):Point
	{
		if (output == null) output = new Point();
		Geometry.addVector2(output, this, v);
		return output;
	}

	/**
		Creates a copy of this Point object.

		@return The new Point object.
	**/
	public function clone():Point
	{
		var output = new Point();
		Geometry.copyVector2(output, this);
		return output;
	}

	/**
		Copies all of the point data from the source Point object into the calling Point
		object.

		@param	sourcePoint	The Point object from which to copy the data.
	**/
	public function copyFrom(sourcePoint:Point):Void
	{
		Geometry.copyVector2(this, sourcePoint);
	}

	/**
		Returns the distance between `pt1` and `pt2`.

		@param pt1 The first point.
		@param pt2 The second point.
		@return The distance between the first and second points.
	**/
	public static function distance(pt1:Point, pt2:Point):Float
	{
		return Geometry.getVector2Distance(pt1, pt2);
	}

	/**
		Determines whether two points are equal. Two points are equal if they have
		the same _x_ and _y_ values.

		@param toCompare The point to be compared.
		@return A value of `true` if the object is equal to this Point
				object; `false` if it is not equal.
	**/
	public function equals(toCompare:Point):Bool
	{
		return toCompare != null && Geometry.equalsVector2(this, toCompare);
	}

	/**
		Determines a point between two specified points. The parameter
		`f` determines where the new interpolated point is located
		relative to the two end points specified by parameters `pt1`
		and `pt2`. The closer the value of the parameter `f`
		is to `1.0`, the closer the interpolated point is to the first
		point (parameter `pt1`). The closer the value of the parameter
		`f` is to 0, the closer the interpolated point is to the second
		point (parameter `pt2`).

		@param pt1 The first point.
		@param pt2 The second point.
		@param f   The level of interpolation between the two points. Indicates
				   where the new point will be, along the line between
				   `pt1` and `pt2`. If `f`=1,
				   `pt1` is returned; if `f`=0,
				   `pt2` is returned.
		@return The new, interpolated point.
	**/
	public static function interpolate(pt1:Point, pt2:Point, f:Float):Point
	{
		var output = new Point();
		Geometry.interpolateVector2(output, pt2, pt1, f);
		return output;
	}

	/**
		Determines a point between two specified points, and sets them on the
		specified output point (or a new point, if null). The parameter
		`f` determines where the new interpolated point is located
		relative to the two end points specified by parameters `pt1`
		and `pt2`. The closer the value of the parameter `f`
		is to `1.0`, the closer the interpolated point is to the first
		point (parameter `pt1`). The closer the value of the parameter
		`f` is to 0, the closer the interpolated point is to the second
		point (parameter `pt2`).

		@param pt1 The first point.
		@param pt2 The second point.
		@param f   The level of interpolation between the two points. Indicates
				   where the new point will be, along the line between
				   `pt1` and `pt2`. If `f`=1,
				   `pt1` is returned; if `f`=0,
				   `pt2` is returned.
		@param output An optional point to be used for the result of the operation.
		@return The new, interpolated point (or the object passed in as the output parameter, if not null).
	**/
	public static function interpolateToOutput(pt1:Point, pt2:Point, f:Float, output:Point):Point
	{
		if (output == null) output = new Point();
		Geometry.interpolateVector2(output, pt2, pt1, f);
		return output;
	}

	/**
		Scales the line segment between (0,0) and the current point to a set
		length.

		@param thickness The scaling value. For example, if the current point is
						 (0,5), and you normalize it to 1, the point returned is
						 at (0,1).
		@return The normalized point.
	**/
	public function normalize(thickness:Float):Void
	{
		Geometry.scaleVector2ToLength(this, this, thickness);
	}

	/**
		Offsets the Point object by the specified amount. The value of
		`dx` is added to the original value of _x_ to create the
		new _x_ value. The value of `dy` is added to the original
		value of _y_ to create the new _y_ value.

		@param dx The amount by which to offset the horizontal coordinate,
				  _x_.
		@param dy The amount by which to offset the vertical coordinate, _y_.
	**/
	public function offset(dx:Float, dy:Float):Void
	{
		Geometry.offsetVector2(this, this, dx, dy);
	}

	/**
		Converts a pair of polar coordinates to a Cartesian point coordinate.

		@param len   The length coordinate of the polar pair.
		@param angle The angle, in radians, of the polar pair.
		@return The Cartesian point.
	**/
	public static function polar(len:Float, angle:Float):Point
	{
		var output = new Point();
		Geometry.setVector2FromPolar(output, len, angle);
		return output;
	}

	/**
		Converts a pair of polar coordinates to a Cartesian point coordinate,
		and sets them on the specified output point (or a new point, if
		null).

		@param len   The length coordinate of the polar pair.
		@param angle The angle, in radians, of the polar pair.
		@param output An optional point to be used for the result of the operation.
		@return The Cartesian point (or the object passed in as the output parameter, if not null).
	**/
	public static function polarToOutput(len:Float, angle:Float, output:Point):Point
	{
		if (output == null) output = new Point();
		Geometry.setVector2FromPolar(output, len, angle);
		return output;
	}

	/**
		Sets the members of Point to the specified values

		@param	xa	the values to set the point to.
		@param	ya
	**/
	public function setTo(xa:Float, ya:Float):Void
	{
		Geometry.setVector2(this, xa, ya);
	}

	/**
		Subtracts the coordinates of another point from the coordinates of this
		point to create a new point.

		@param v The point to be subtracted.
		@return The new point.
	**/
	public function subtract(v:Point):Point
	{
		var output = new Point();
		Geometry.subtractVector2(output, this, v);
		return output;
	}

	/**
		Subtracts the coordinates of another point from the coordinates of this
		point, and sets them on the specified output point (or a new point, if
		null).

		@param v The point to be subtracted.
		@param output An optional point to be used for the result of the operation.
		@return The new point (or the object passed in as the output parameter, if not null).
	**/
	public function subtractToOutput(v:Point, output:Point):Point
	{
		if (output == null) output = new Point();
		Geometry.subtractVector2(output, this, v);
		return output;
	}

	/**
		Returns a string that contains the values of the _x_ and _y_
		coordinates. The string has the form `"(x=_x_,
		y=_y_)"`, so calling the `toString()` method for a
		point at 23,17 would return `"(x=23, y=17)"`.

		@return The string representation of the coordinates.
	**/
	public function toString():String
	{
		return '(x=$x, y=$y)';
	}

	// Getters & Setters
	@:noCompletion private function get_length():Float
	{
		return Geometry.getVector2Length(this);
	}
}
#else
typedef Point = flash.geom.Point;
#end

#if (flight >= "0.6.0")
private enum abstract PointOperation(Int)
{
	var Add = 0;
	var Subtract = 1;
	var Interpolate = 2;
}

// OpenFL value objects keep writable Float fields. Native handles are transient
// owned marshalling buffers; none is retained or cast from a Haxe object.
@:unreflective
private class Geometry
{
	public static inline function setVector2(out:Point, x:Float, y:Float):Void
	{
		out.x = x;
		out.y = y;
	}

	public static inline function copyVector2(out:Point, source:Point):Void
	{
		var x = source.x;
		var y = source.y;
		setVector2(out, x, y);
	}

	private static function binary(out:Point, a:Point, b:Point, operation:PointOperation, factor:Float = 0):Void
	{
		NativeScope.run(function(scope) {
			var ax = a.x;
			var ay = a.y;
			var bx = b.x;
			var by = b.y;
			var nativeA = scope.vector2(ax, ay);
			var nativeB = scope.vector2(bx, by);
			var nativeOut = scope.vector2(0, 0);
			switch (operation)
			{
				case Add: flightAddVector2(nativeOut, nativeA, nativeB);
				case Subtract: flightSubtractVector2(nativeOut, nativeA, nativeB);
				case Interpolate: flightInterpolateVector2(nativeOut, nativeA, nativeB, factor);
			}
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function addVector2(out:Point, a:Point, b:Point):Void
	{
		binary(out, a, b, Add);
	}

	public static function subtractVector2(out:Point, a:Point, b:Point):Void
	{
		binary(out, a, b, Subtract);
	}

	public static function interpolateVector2(out:Point, a:Point, b:Point, f:Float):Void
	{
		binary(out, a, b, Interpolate, f);
	}

	public static function equalsVector2(a:Point, b:Point):Bool
	{
		return NativeScope.run(function(scope) {
			var ax = a.x;
			var ay = a.y;
			var bx = b.x;
			var by = b.y;
			var nativeA = scope.vector2(ax, ay);
			var nativeB = scope.vector2(bx, by);
			var result = flightEqualsVector2(nativeA, nativeB);
			return result;
		});
	}

	public static function getVector2Distance(a:Point, b:Point):Float
	{
		return NativeScope.run(function(scope) {
			var ax = a.x;
			var ay = a.y;
			var bx = b.x;
			var by = b.y;
			var nativeA = scope.vector2(ax, ay);
			var nativeB = scope.vector2(bx, by);
			var result = flightGetVector2Distance(nativeA, nativeB);
			return result;
		});
	}

	public static function getVector2Length(source:Point):Float
	{
		return NativeScope.run(function(scope) {
			var native = scope.vector2(source.x, source.y);
			var result = flightGetVector2Length(native);
			return result;
		});
	}

	public static function scaleVector2ToLength(out:Point, source:Point, length:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = scope.vector2(source.x, source.y);
			var nativeOut = scope.vector2(0, 0);
			flightScaleVector2ToLength(nativeOut, native, length);
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function offsetVector2(out:Point, source:Point, dx:Float, dy:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = scope.vector2(source.x, source.y);
			var nativeOut = scope.vector2(0, 0);
			flightOffsetVector2(nativeOut, native, dx, dy);
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function setVector2FromPolar(out:Point, length:Float, angle:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = scope.vector2(0, 0);
			flightSetVector2FromPolar(native, length, angle);
			copyTo(out, native);
			return 0;
		});
	}

	private static function copyTo(out:Point, native:FlightVector2):Void
	{
		out.x = native.x;
		out.y = native.y;
	}
}

@:unreflective
private class NativeScope
{
	private var releases:Array<Void->Void> = [];
	public function new() {}

	public function vector2(x:Float, y:Float):FlightVector2
	{
		var value = flightCreateVector2(x, y);
		releases.push(() -> flightFreeVector2(value));
		return value;
	}

	private function close():Void
	{
		while (releases.length > 0) releases.pop()();
	}

	public static function run<T>(operation:NativeScope->T):T
	{
		var scope = new NativeScope();
		var result:T;
		try
		{
			result = operation(scope);
		}
		catch (error:Dynamic)
		{
			scope.close();
			throw error;
		}
		scope.close();
		return result;
	}
}
#end
