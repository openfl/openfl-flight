package openfl.geom._internal;

#if (!flash && flight >= "0.6.0")
import flight.Geometry.createMatrix as flightCreateMatrix;
import flight.Geometry.createRectangle as flightCreateRectangle;
import flight.Geometry.createVector2 as flightCreateVector2;
import flight.Geometry.createVector3 as flightCreateVector3;
import flight.Geometry.createVector4 as flightCreateVector4;
import flight.Matrix as FlightMatrix;
import flight.Rectangle as FlightRectangle;
import flight.Vector2 as FlightVector2;
import flight.Vector3 as FlightVector3;
import flight.Vector4 as FlightVector4;

/**
	The Flight values a geom call works on. Each thread keeps one scope whose values are made once and
	reused: a call takes the next free ones, sets them, and gives them back when it returns, so a
	`Matrix.translate` or `Rectangle.intersection` allocates nothing on either side of the binding.
	Flixel transforms every sprite every frame, and making and freeing native values per call cost
	several times the arithmetic.
**/
@:unreflective
@:noCompletion
class FlightGeometryScope
{
	#if target.threaded
	private static var scopes = new sys.thread.Tls<FlightGeometryScope>();
	#else
	private static var scope:FlightGeometryScope;
	#end

	private var matrices:Array<MatrixSlot> = [];
	private var rectangles:Array<RectangleSlot> = [];
	private var vectors2:Array<Vector2Slot> = [];
	private var vectors3:Array<Vector3Slot> = [];
	private var vectors4:Array<Vector4Slot> = [];
	private var matrixCount = 0;
	private var rectangleCount = 0;
	private var vector2Count = 0;
	private var vector3Count = 0;
	private var vector4Count = 0;
	// The counts each open call started from, five to a call
	private var marks:Array<Int> = [];

	private function new() {}

	/**
		This thread's scope, opened for one call. `close` gives back what the call took.
	**/
	public static function open():FlightGeometryScope
	{
		#if target.threaded
		var current = scopes.value;
		if (current == null) scopes.value = current = new FlightGeometryScope();
		#else
		var current = scope;
		if (current == null) scope = current = new FlightGeometryScope();
		#end
		current.marks.push(current.matrixCount);
		current.marks.push(current.rectangleCount);
		current.marks.push(current.vector2Count);
		current.marks.push(current.vector3Count);
		current.marks.push(current.vector4Count);
		return current;
	}

	/**
		How many native values this thread's scope holds and how many calls are open on it, for the test that a throwing
		call gives back what it took (test/geom-scope).
	**/
	public static function stats():{values:Int, open:Int}
	{
		#if target.threaded
		var current = scopes.value;
		#else
		var current = scope;
		#end
		if (current == null) return {values: 0, open: 0};
		return {
			values: current.matrices.length + current.rectangles.length + current.vectors2.length + current.vectors3.length
				+ current.vectors4.length,
			open: Std.int(current.marks.length / 5)
		};
	}

	public function close():Void
	{
		vector4Count = marks.pop();
		vector3Count = marks.pop();
		vector2Count = marks.pop();
		rectangleCount = marks.pop();
		matrixCount = marks.pop();
	}

	public static function run<T>(operation:FlightGeometryScope->T):T
	{
		var scope = open();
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

	public function matrix(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):FlightMatrix
	{
		if (matrixCount == matrices.length)
		{
			var slot = new MatrixSlot();
			slot.value = flightCreateMatrix(a, b, c, d, tx, ty);
			matrices.push(slot);
			matrixCount++;
			return slot.value;
		}
		var value = matrices[matrixCount++].value;
		value.a = a;
		value.b = b;
		value.c = c;
		value.d = d;
		value.tx = tx;
		value.ty = ty;
		return value;
	}

	public function rectangle(x:Float, y:Float, width:Float, height:Float):FlightRectangle
	{
		if (rectangleCount == rectangles.length)
		{
			var slot = new RectangleSlot();
			slot.value = flightCreateRectangle(x, y, width, height);
			rectangles.push(slot);
			rectangleCount++;
			return slot.value;
		}
		var value = rectangles[rectangleCount++].value;
		value.x = x;
		value.y = y;
		value.width = width;
		value.height = height;
		return value;
	}

	public function vector2(x:Float, y:Float):FlightVector2
	{
		if (vector2Count == vectors2.length)
		{
			var slot = new Vector2Slot();
			slot.value = flightCreateVector2(x, y);
			vectors2.push(slot);
			vector2Count++;
			return slot.value;
		}
		var value = vectors2[vector2Count++].value;
		value.x = x;
		value.y = y;
		return value;
	}

	public function vector3(x:Float, y:Float, z:Float):FlightVector3
	{
		if (vector3Count == vectors3.length)
		{
			var slot = new Vector3Slot();
			slot.value = flightCreateVector3(x, y, z);
			vectors3.push(slot);
			vector3Count++;
			return slot.value;
		}
		var value = vectors3[vector3Count++].value;
		value.x = x;
		value.y = y;
		value.z = z;
		return value;
	}

	public function vector4(x:Float, y:Float, z:Float, w:Float):FlightVector4
	{
		if (vector4Count == vectors4.length)
		{
			var slot = new Vector4Slot();
			slot.value = flightCreateVector4(x, y, z, w);
			vectors4.push(slot);
			vector4Count++;
			return slot.value;
		}
		var value = vectors4[vector4Count++].value;
		value.x = x;
		value.y = y;
		value.z = z;
		value.w = w;
		return value;
	}
}

// A Haxe array can't hold Flight's value on every target (a raw pointer on hxcpp), so each is kept in one of these;
// it is set after construction, as hxcpp's reflective constructor would pass it as Dynamic
@:unreflective
@:noCompletion
private class MatrixSlot
{
	public var value:FlightMatrix;

	public function new() {}
}

@:unreflective
@:noCompletion
private class RectangleSlot
{
	public var value:FlightRectangle;

	public function new() {}
}

@:unreflective
@:noCompletion
private class Vector2Slot
{
	public var value:FlightVector2;

	public function new() {}
}

@:unreflective
@:noCompletion
private class Vector3Slot
{
	public var value:FlightVector3;

	public function new() {}
}

@:unreflective
@:noCompletion
private class Vector4Slot
{
	public var value:FlightVector4;

	public function new() {}
}
#end
