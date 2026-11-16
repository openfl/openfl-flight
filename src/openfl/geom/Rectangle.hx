package openfl.geom;

#if !flash
#if (flight >= "0.6.0")
import flight.Matrix as FlightMatrix;
import flight.Rectangle as FlightRectangle;
import flight.Vector2 as FlightVector2;
import flight.Geometry.computeRectangleIntersection as flightComputeRectangleIntersection;
import flight.Geometry.containsRectanglePointXy as flightContainsRectanglePointXy;
import flight.Geometry.createMatrix as flightCreateMatrix;
import flight.Geometry.createRectangle as flightCreateRectangle;
import flight.Geometry.createVector2 as flightCreateVector2;
import flight.Geometry.enclosesRectangle as flightEnclosesRectangle;
import flight.Geometry.equalsRectangle as flightEqualsRectangle;
import flight.Geometry.freeMatrix as flightFreeMatrix;
import flight.Geometry.freeRectangle as flightFreeRectangle;
import flight.Geometry.freeVector2 as flightFreeVector2;
import flight.Geometry.getRectangleBottom as flightGetRectangleBottom;
import flight.Geometry.getRectangleBottomRight as flightGetRectangleBottomRight;
import flight.Geometry.getRectangleLeft as flightGetRectangleLeft;
import flight.Geometry.getRectangleRight as flightGetRectangleRight;
import flight.Geometry.getRectangleSize as flightGetRectangleSize;
import flight.Geometry.getRectangleTop as flightGetRectangleTop;
import flight.Geometry.getRectangleTopLeft as flightGetRectangleTopLeft;
import flight.Geometry.inflateRectangle as flightInflateRectangle;
import flight.Geometry.intersectsRectangle as flightIntersectsRectangle;
import flight.Geometry.matrixTransformRectangle as flightMatrixTransformRectangle;
import flight.Geometry.mergeRectangle as flightMergeRectangle;
import flight.Geometry.offsetRectangle as flightOffsetRectangle;
import flight.Geometry.offsetRectangleByPoint as flightOffsetRectangleByPoint;
import flight.Geometry.setRectangleBottom as flightSetRectangleBottom;
import flight.Geometry.setRectangleBottomRight as flightSetRectangleBottomRight;
import flight.Geometry.setRectangleLeft as flightSetRectangleLeft;
import flight.Geometry.setRectangleRight as flightSetRectangleRight;
import flight.Geometry.setRectangleSize as flightSetRectangleSize;
import flight.Geometry.setRectangleTop as flightSetRectangleTop;
import flight.Geometry.setRectangleTopLeft as flightSetRectangleTopLeft;
#else
import flight.Geometry;
#end

/**
	A Rectangle object is an area defined by its position, as indicated by its
	top-left corner point(_x_, _y_) and by its width and its height.


	The `x`, `y`, `width`, and
	`height` properties of the Rectangle class are independent of
	each other; changing the value of one property has no effect on the others.
	However, the `right` and `bottom` properties are
	integrally related to those four properties. For example, if you change the
	value of the `right` property, the value of the
	`width` property changes; if you change the `bottom`
	property, the value of the `height` property changes.

	The following methods and properties use Rectangle objects:


	* The `applyFilter()`, `colorTransform()`,
	`copyChannel()`, `copyPixels()`, `draw()`,
	`fillRect()`, `generateFilterRect()`,
	`getColorBoundsRect()`, `getPixels()`,
	`merge()`, `paletteMap()`,
	`pixelDisolve()`, `setPixels()`, and
	`threshold()` methods, and the `rect` property of the
	BitmapData class
	* The `getBounds()` and `getRect()` methods, and
	the `scrollRect` and `scale9Grid` properties of the
	DisplayObject class
	* The `getCharBoundaries()` method of the TextField
	class
	* The `pixelBounds` property of the Transform class
	* The `bounds` parameter for the `startDrag()`
	method of the Sprite class
	* The `printArea` parameter of the `addPage()`
	method of the PrintJob class


	You can use the `new Rectangle()` constructor to create a
	Rectangle object.

	**Note:** The Rectangle class does not define a rectangular Shape
	display object. To draw a rectangular Shape object onscreen, use the
	`drawRect()` method of the Graphics class.

	@see [Working with geometry](https://books.openfl.org/openfl-developers-guide/working-with-geometry/)
	@see [Using Rectangle objects](https://books.openfl.org/openfl-developers-guide/working-with-geometry/using-rectangle-objects.html)
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Rectangle
{
	/**
		The sum of the `y` and `height` properties.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var bottom(get, set):Float;

	/**
		The location of the Rectangle object's bottom-right corner, determined
		by the values of the `right` and `bottom` properties.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var bottomRight(get, set):Point;

	/**
		The height of the rectangle, in pixels. Changing the `height` value of
		a Rectangle object has no effect on the `x`, `y`, and `width`
		properties.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var height:Float;

	/**
		The _x_ coordinate of the top-left corner of the rectangle. Changing
		the `left` property of a Rectangle object has no effect on the `y` and
		`height` properties. However it does affect the `width` property,
		whereas changing the `x` value does _not_ affect the `width` property.

		The value of the `left` property is equal to the value of the `x`
		property.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var left(get, set):Float;

	/**
		The sum of the `x` and `width` properties.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var right(get, set):Float;

	/**
		The size of the Rectangle object, expressed as a Point object with the
		values of the `width` and `height` properties.
	**/
	public var size(get, set):Point;

	/**
		The _y_ coordinate of the top-left corner of the rectangle. Changing
		the `top` property of a Rectangle object has no effect on the `x` and
		`width` properties. However it does affect the `height` property,
		whereas changing the `y` value does _not_ affect the `height`
		property.
		The value of the `top` property is equal to the value of the `y`
		property.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var top(get, set):Float;

	/**
		The location of the Rectangle object's top-left corner, determined by
		the _x_ and _y_ coordinates of the point.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var topLeft(get, set):Point;

	/**
		The width of the rectangle, in pixels. Changing the `width` value of a
		Rectangle object has no effect on the `x`, `y`, and `height`
		properties.

		![A rectangle image showing location and measurement properties.](/images/rectangle.jpg)
	**/
	public var width:Float;

	/**
		The _x_ coordinate of the top-left corner of the rectangle. Changing
		the value of the `x` property of a Rectangle object has no
		effect on the `y`, `width`, and `height`
		properties.

		The value of the `x` property is equal to the value of the
		`left` property.
	**/
	public var x:Float;

	/**
		The _y_ coordinate of the top-left corner of the rectangle. Changing
		the value of the `y` property of a Rectangle object has no
		effect on the `x`, `width`, and `height`
		properties.

		The value of the `y` property is equal to the value of the
		`top` property.
	**/
	public var y:Float;

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperties(Rectangle.prototype, {
			"bottom": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_bottom (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_bottom (v); }")
			},
			"bottomRight": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_bottomRight (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_bottomRight (v); }")
			},
			"left": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_left (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_left (v); }")
			},
			"right": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_right (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_right (v); }")
			},
			"size": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_size (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_size (v); }")
			},
			"top": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_top (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_top (v); }")
			},
			"topLeft": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_topLeft (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_topLeft (v); }")
			},
		});
	}
	#end

	/**
		Creates a new Rectangle object with the top-left corner specified by the
		`x` and `y` parameters and with the specified
		`width` and `height` parameters. If you call this
		function without parameters, a rectangle with `x`,
		`y`, `width`, and `height` properties set
		to 0 is created.

		@param x      The _x_ coordinate of the top-left corner of the
					  rectangle.
		@param y      The _y_ coordinate of the top-left corner of the
					  rectangle.
		@param width  The width of the rectangle, in pixels.
		@param height The height of the rectangle, in pixels.
	**/
	public function new(x:Float = 0, y:Float = 0, width:Float = 0, height:Float = 0):Void
	{
		Geometry.setRectangle(this, x, y, width, height);
	}

	/**
		Returns a new Rectangle object with the same values for the
		`x`, `y`, `width`, and
		`height` properties as the original Rectangle object.

		@return A new Rectangle object with the same values for the
				`x`, `y`, `width`, and
				`height` properties as the original Rectangle object.
	**/
	public function clone():Rectangle
	{
		var output = new Rectangle();
		Geometry.copyRectangle(output, this);
		return output;
	}

	/**
		Determines whether the specified point is contained within the rectangular
		region defined by this Rectangle object.

		@param x The _x_ coordinate (horizontal position) of the point.
		@param y The _y_ coordinate (vertical position) of the point.
		@return A value of `true` if the Rectangle object contains the
				specified point; otherwise `false`.
	**/
	public function contains(x:Float, y:Float):Bool
	{
		return width > 0 && height > 0 && Geometry.containsRectanglePointXY(this, x, y);
	}

	/**
		Determines whether the specified point is contained within the rectangular
		region defined by this Rectangle object. This method is similar to the
		`Rectangle.contains()` method, except that it takes a Point
		object as a parameter.

		@param point The point, as represented by its _x_ and _y_
					 coordinates.
		@return A value of `true` if the Rectangle object contains the
				specified point; otherwise `false`.
	**/
	public function containsPoint(point:Point):Bool
	{
		return contains(point.x, point.y);
	}

	/**
		Determines whether the Rectangle object specified by the `rect`
		parameter is contained within this Rectangle object. A Rectangle object is
		said to contain another if the second Rectangle object falls entirely
		within the boundaries of the first.

		@param rect The Rectangle object being checked.
		@return A value of `true` if the Rectangle object that you
				specify is contained by this Rectangle object; otherwise
				`false`.
	**/
	public function containsRect(rect:Rectangle):Bool
	{
		if (width > 0 && height > 0 && rect.width > 0 && rect.height > 0)
		{
			return Geometry.enclosesRectangle(this, rect);
		}

		if (rect.width <= 0 || rect.height <= 0)
		{
			return rect.x > x && rect.y > y && rect.right < right && rect.bottom < bottom;
		}
		else
		{
			return rect.x >= x && rect.y >= y && rect.right <= right && rect.bottom <= bottom;
		}
	}

	/**
		Copies all of rectangle data from the source Rectangle object into the calling
		Rectangle object.

		@param	sourceRect	The Rectangle object from which to copy the data.
	**/
	public function copyFrom(sourceRect:Rectangle):Void
	{
		Geometry.copyRectangle(this, sourceRect);
	}

	/**
		Determines whether the object specified in the `toCompare`
		parameter is equal to this Rectangle object. This method compares the
		`x`, `y`, `width`, and
		`height` properties of an object against the same properties of
		this Rectangle object.

		@param toCompare The rectangle to compare to this Rectangle object.
		@return A value of `true` if the object has exactly the same
				values for the `x`, `y`, `width`,
				and `height` properties as this Rectangle object;
				otherwise `false`.
	**/
	public function equals(toCompare:Rectangle):Bool
	{
		return toCompare != null && Geometry.equalsRectangle(this, toCompare);
	}

	/**
		Increases the size of the Rectangle object by the specified amounts,
		in pixels. The center point of the Rectangle object stays the same,
		and its size increases to the left and right by the `dx` value, and to
		the top and the bottom by the `dy` value.

		@param dx The value to be added to the left and the right of the
				  Rectangle object. The following equation is used to
				  calculate the new width and position of the rectangle:

				  ```haxe
				  x -= dx;
				  width += 2 * dx;
				  ```
		@param dy The value to be added to the top and the bottom of the
				  Rectangle. The following equation is used to calculate the
				  new height and position of the rectangle:

				  ```haxe
				  y -= dy;
				  height += 2 * dy;
				  ```
	**/
	public function inflate(dx:Float, dy:Float):Void
	{
		Geometry.inflateRectangle(this, this, dx, dy);
	}

	/**
		Increases the size of the Rectangle object. This method is similar to
		the `Rectangle.inflate()` method except it takes a Point object as a
		parameter.
		The following two code examples give the same result:

		```haxe
		var rect1 = new Rectangle(0,0,2,5);
		rect1.inflate(2,2);
		```
		```haxe
		var rect1 = new Rectangle(0,0,2,5);
		var pt1 = new Point(2,2);
		rect1.inflatePoint(pt1);
		```

		@param point The `x` property of this Point object is used to increase
					 the horizontal dimension of the Rectangle object. The `y`
					 property is used to increase the vertical dimension of
					 the Rectangle object.
	**/
	public function inflatePoint(point:Point):Void
	{
		inflate(point.x, point.y);
	}

	/**
		If the Rectangle object specified in the `toIntersect` parameter
		intersects with this Rectangle object, returns the area of
		intersection as a Rectangle object. If the rectangles do not
		intersect, this method returns an empty Rectangle object with its
		properties set to 0.

		![The resulting intersection rectangle.](/images/rectangle_intersect.jpg)

		@param toIntersect The Rectangle object to compare against to see if
						   it intersects with this Rectangle object.
		@return A Rectangle object that equals the area of intersection. If
				the rectangles do not intersect, this method returns an empty
				Rectangle object; that is, a rectangle with its `x`, `y`,
				`width`, and `height` properties set to 0.
	**/
	public function intersection(toIntersect:Rectangle):Rectangle
	{
		var output = new Rectangle();
		if (width >= 0 && height >= 0 && toIntersect.width >= 0 && toIntersect.height >= 0)
		{
			Geometry.computeRectangleIntersection(output, this, toIntersect);
			return output;
		}

		var x0 = x < toIntersect.x ? toIntersect.x : x;
		var x1 = right > toIntersect.right ? toIntersect.right : right;

		if (x1 <= x0)
		{
			return new Rectangle();
		}

		var y0 = y < toIntersect.y ? toIntersect.y : y;
		var y1 = bottom > toIntersect.bottom ? toIntersect.bottom : bottom;

		if (y1 <= y0)
		{
			return new Rectangle();
		}

		Geometry.setRectangle(output, x0, y0, x1 - x0, y1 - y0);
		return output;
	}

	/**
		If the Rectangle object specified in the `toIntersect` parameter
		intersects with this Rectangle object, returns the area of
		intersection as a Rectangle object. If the rectangles do not
		intersect, this method returns an empty Rectangle object with its
		properties set to 0.

		![The resulting intersection rectangle.](/images/rectangle_intersect.jpg)

		@param toIntersect The Rectangle object to compare against to see if
						   it intersects with this Rectangle object.
		@param output An optional Rectangle to be used as the output value,
					  avoiding the creation of a new object
		@return A Rectangle object that equals the area of intersection. If
				the rectangles do not intersect, this method returns an empty
				Rectangle object; that is, a rectangle with its `x`, `y`,
				`width`, and `height` properties set to 0.
	**/
	public function intersectionToOutput(toIntersect:Rectangle, output:Rectangle):Rectangle
	{
		if (output == null)
		{
			output = new Rectangle();
		}

		if (width >= 0 && height >= 0 && toIntersect.width >= 0 && toIntersect.height >= 0)
		{
			Geometry.computeRectangleIntersection(output, this, toIntersect);
			return output;
		}

		var x0 = x < toIntersect.x ? toIntersect.x : x;
		var x1 = right > toIntersect.right ? toIntersect.right : right;

		if (x1 <= x0)
		{
			output.setTo(0.0, 0.0, 0.0, 0.0);
			return output;
		}

		var y0 = y < toIntersect.y ? toIntersect.y : y;
		var y1 = bottom > toIntersect.bottom ? toIntersect.bottom : bottom;

		if (y1 <= y0)
		{
			output.setTo(0.0, 0.0, 0.0, 0.0);
			return output;
		}

		output.setTo(x0, y0, x1 - x0, y1 - y0);
		return output;
	}

	/**
		Determines whether the object specified in the `toIntersect`
		parameter intersects with this Rectangle object. This method checks the
		`x`, `y`, `width`, and
		`height` properties of the specified Rectangle object to see if
		it intersects with this Rectangle object.

		@param toIntersect The Rectangle object to compare against this Rectangle
						   object.
		@return A value of `true` if the specified object intersects
				with this Rectangle object; otherwise `false`.
	**/
	public function intersects(toIntersect:Rectangle):Bool
	{
		if (width >= 0 && height >= 0 && toIntersect.width >= 0 && toIntersect.height >= 0)
		{
			return Geometry.intersectsRectangle(this, toIntersect);
		}

		var x0 = x < toIntersect.x ? toIntersect.x : x;
		var x1 = right > toIntersect.right ? toIntersect.right : right;

		if (x1 <= x0)
		{
			return false;
		}

		var y0 = y < toIntersect.y ? toIntersect.y : y;
		var y1 = bottom > toIntersect.bottom ? toIntersect.bottom : bottom;

		return y1 > y0;
	}

	/**
		Determines whether or not this Rectangle object is empty.

		@return A value of `true` if the Rectangle object's width or
				height is less than or equal to 0; otherwise `false`.
	**/
	public function isEmpty():Bool
	{
		return (width <= 0 || height <= 0);
	}

	/**
		Adjusts the location of the Rectangle object, as determined by its
		top-left corner, by the specified amounts.

		@param dx Moves the _x_ value of the Rectangle object by this amount.
		@param dy Moves the _y_ value of the Rectangle object by this amount.
	**/
	public function offset(dx:Float, dy:Float):Void
	{
		Geometry.offsetRectangle(this, this, dx, dy);
	}

	/**
		Adjusts the location of the Rectangle object using a Point object as a
		parameter. This method is similar to the `Rectangle.offset()`
		method, except that it takes a Point object as a parameter.

		@param point A Point object to use to offset this Rectangle object.
	**/
	public function offsetPoint(point:Point):Void
	{
		Geometry.offsetRectangleByPoint(this, this, point);
	}

	/**
		Sets all of the Rectangle object's properties to 0. A Rectangle object is
		empty if its width or height is less than or equal to 0.

		 This method sets the values of the `x`, `y`,
		`width`, and `height` properties to 0.

	**/
	public function setEmpty():Void
	{
		Geometry.setEmptyRectangle(this);
	}

	/**
		Sets the members of Rectangle to the specified values.

		@param xa      The _x_ coordinate of the top-left corner of the
					   rectangle.
		@param ya      The _y_ coordinate of the top-left corner of the
					   rectangle.
		@param widtha  The width of the rectangle, in pixels.
		@param heighta The height of the rectangle, in pixels.
	**/
	public function setTo(xa:Float, ya:Float, widtha:Float, heighta:Float):Void
	{
		Geometry.setRectangle(this, xa, ya, widtha, heighta);
	}

	public function toString():String
	{
		return '(x=$x, y=$y, width=$width, height=$height)';
	}

	/**
		Adds two rectangles together to create a new Rectangle object, by
		filling in the horizontal and vertical space between the two
		rectangles.

		![The resulting union rectangle.](/images/rectangle_union.jpg)

		**Note:** The `union()` method ignores rectangles with `0` as the
		height or width value, such as: `var rect2:Rectangle = new Rectangle(300,300,50,0);`

		@param toUnion A Rectangle object to add to this Rectangle object.
		@return A new Rectangle object that is the union of the two
				rectangles.
	**/
	public function union(toUnion:Rectangle):Rectangle
	{
		if (width == 0 || height == 0)
		{
			return toUnion.clone();
		}
		else if (toUnion.width == 0 || toUnion.height == 0)
		{
			return clone();
		}
		else if (width > 0 && height > 0 && toUnion.width > 0 && toUnion.height > 0)
		{
			var output = new Rectangle();
			Geometry.mergeRectangle(output, this, toUnion);
			return output;
		}

		var x0 = x > toUnion.x ? toUnion.x : x;
		var x1 = right < toUnion.right ? toUnion.right : right;
		var y0 = y > toUnion.y ? toUnion.y : y;
		var y1 = bottom < toUnion.bottom ? toUnion.bottom : bottom;

		return new Rectangle(x0, y0, x1 - x0, y1 - y0);
	}

	/**
		Adds two rectangles together to create a new Rectangle object, by
		filling in the horizontal and vertical space between the two
		rectangles.

		![The resulting union rectangle.](/images/rectangle_union.jpg)

		**Note:** The `union()` method ignores rectangles with `0` as the
		height or width value, such as: `var rect2:Rectangle = new Rectangle(300,300,50,0);`

		@param toUnion A Rectangle object to add to this Rectangle object.
		@param output An optional Rectangle to be used as the output value,
					  avoiding the creation of a new object
		@return A new Rectangle object (or the object passed in as the output
				parameter, if not null) that is the union of the two rectangles.
	**/
	public function unionToOutput(toUnion:Rectangle, output:Rectangle):Rectangle
	{
		if (output == null)
		{
			output = new Rectangle();
		}

		if (width == 0 || height == 0)
		{
			output.setTo(toUnion.x, toUnion.y, toUnion.width, toUnion.height);
			return output;
		}
		else if (toUnion.width == 0 || toUnion.height == 0)
		{
			output.setTo(x, y, width, height);
			return output;
		}
		else if (width > 0 && height > 0 && toUnion.width > 0 && toUnion.height > 0)
		{
			Geometry.mergeRectangle(output, this, toUnion);
			return output;
		}

		var x0 = x > toUnion.x ? toUnion.x : x;
		var x1 = right < toUnion.right ? toUnion.right : right;
		var y0 = y > toUnion.y ? toUnion.y : y;
		var y1 = bottom < toUnion.bottom ? toUnion.bottom : bottom;

		output.setTo(x0, y0, x1 - x0, y1 - y0);
		return output;
	}

	@:noCompletion private function __contract(x:Float, y:Float, width:Float, height:Float):Void
	{
		if (this.width == 0 && this.height == 0)
		{
			return;
		}

		var offsetX = 0.0;
		var offsetY = 0.0;
		var offsetRight = 0.0;
		var offsetBottom = 0.0;

		if (this.x < x) offsetX = x - this.x;
		if (this.y < y) offsetY = y - this.y;
		if (this.right > x + width) offsetRight = (x + width) - this.right;
		if (this.bottom > y + height) offsetBottom = (y + height) - this.bottom;

		this.x += offsetX;
		this.y += offsetY;
		this.width += offsetRight - offsetX;
		this.height += offsetBottom - offsetY;
	}

	@:noCompletion private function __expand(x:Float, y:Float, width:Float, height:Float):Void
	{
		if (this.width == 0 && this.height == 0)
		{
			this.x = x;
			this.y = y;
			this.width = width;
			this.height = height;
			return;
		}

		var cacheRight = right;
		var cacheBottom = bottom;

		if (this.x > x)
		{
			this.x = x;
			this.width = cacheRight - x;
		}
		if (this.y > y)
		{
			this.y = y;
			this.height = cacheBottom - y;
		}
		if (cacheRight < x + width) this.width = x + width - this.x;
		if (cacheBottom < y + height) this.height = y + height - this.y;
	}

	@:noCompletion private function __transform(rect:Rectangle, m:Matrix):Void
	{
		Geometry.matrixTransformRectangle(rect, m, this);
	}

	// Getters & Setters
	@:noCompletion private function get_bottom():Float
	{
		return Geometry.getRectangleBottom(this);
	}

	@:noCompletion private function set_bottom(b:Float):Float
	{
		Geometry.setRectangleBottom(this, b);
		return b;
	}

	@:noCompletion private function get_bottomRight():Point
	{
		var output = new Point();
		Geometry.getRectangleBottomRight(output, this);
		return output;
	}

	@:noCompletion private function set_bottomRight(p:Point):Point
	{
		Geometry.setRectangleBottomRight(this, p);
		return p.clone();
	}

	@:noCompletion private function get_left():Float
	{
		return Geometry.getRectangleLeft(this);
	}

	@:noCompletion private function set_left(l:Float):Float
	{
		Geometry.setRectangleLeft(this, l);
		return l;
	}

	@:noCompletion private function get_right():Float
	{
		return Geometry.getRectangleRight(this);
	}

	@:noCompletion private function set_right(r:Float):Float
	{
		Geometry.setRectangleRight(this, r);
		return r;
	}

	@:noCompletion private function get_size():Point
	{
		var output = new Point();
		Geometry.getRectangleSize(output, this);
		return output;
	}

	@:noCompletion private function set_size(p:Point):Point
	{
		Geometry.setRectangleSize(this, p);
		return p.clone();
	}

	@:noCompletion private function get_top():Float
	{
		return Geometry.getRectangleTop(this);
	}

	@:noCompletion private function set_top(t:Float):Float
	{
		Geometry.setRectangleTop(this, t);
		return t;
	}

	@:noCompletion private function get_topLeft():Point
	{
		var output = new Point();
		Geometry.getRectangleTopLeft(output, this);
		return output;
	}

	@:noCompletion private function set_topLeft(p:Point):Point
	{
		Geometry.setRectangleTopLeft(this, p);
		return p.clone();
	}
}
#else
typedef Rectangle = flash.geom.Rectangle;
#end

#if (flight >= "0.6.0")
@:unreflective
private class Geometry
{
	public static inline function setRectangle(out:Rectangle, x:Float, y:Float, width:Float, height:Float):Void
	{
		out.x = x; out.y = y; out.width = width; out.height = height;
	}

	public static inline function copyRectangle(out:Rectangle, source:Rectangle):Void
	{
		setRectangle(out, source.x, source.y, source.width, source.height);
	}

	public static inline function setEmptyRectangle(out:Rectangle):Void
	{
		setRectangle(out, 0, 0, 0, 0);
	}

	private static function from(scope:NativeScope, source:Rectangle):FlightRectangle
	{
		return scope.rectangle(source.x, source.y, source.width, source.height);
	}

	private static function copyTo(out:Rectangle, native:FlightRectangle):Void
	{
		setRectangle(out, native.x, native.y, native.width, native.height);
	}

	private static function read(source:Rectangle, edge:Int):Float
	{
		return NativeScope.run(function(scope) {
			var native = from(scope, source);
			var result = switch (edge)
			{
				case 0: flightGetRectangleBottom(native);
				case 1: flightGetRectangleLeft(native);
				case 2: flightGetRectangleRight(native);
				case 3: flightGetRectangleTop(native);
				default: throw "Invalid native Rectangle edge";
			};
			return result;
		});
	}

	private static function write(target:Rectangle, value:Float, edge:Int):Void
	{
		NativeScope.run(function(scope) {
			var native = from(scope, target);
			switch (edge)
			{
				case 0: flightSetRectangleBottom(native, value);
				case 1: flightSetRectangleLeft(native, value);
				case 2: flightSetRectangleRight(native, value);
				case 3: flightSetRectangleTop(native, value);
				default: throw "Invalid native Rectangle edge";
			}
			copyTo(target, native);
			return 0;
		});
	}

	private static function getPoint(out:Point, source:Rectangle, corner:Int):Void
	{
		NativeScope.run(function(scope) {
			var native = from(scope, source);
			var point = scope.vector2(0, 0);
			switch (corner)
			{
				case 0: flightGetRectangleBottomRight(point, native);
				case 1: flightGetRectangleSize(point, native);
				case 2: flightGetRectangleTopLeft(point, native);
				default: throw "Invalid native Rectangle corner";
			}
			out.x = point.x; out.y = point.y;
			return 0;
		});
	}

	private static function setPoint(target:Rectangle, point:Point, corner:Int):Void
	{
		NativeScope.run(function(scope) {
			var x = point.x; var y = point.y;
			var native = from(scope, target);
			var nativePoint = scope.vector2(x, y);
			switch (corner)
			{
				case 0: flightSetRectangleBottomRight(native, nativePoint);
				case 1: flightSetRectangleSize(native, nativePoint);
				case 2: flightSetRectangleTopLeft(native, nativePoint);
				default: throw "Invalid native Rectangle corner";
			}
			copyTo(target, native);
			return 0;
		});
	}

	private static function query(a:Rectangle, b:Rectangle, operation:Int):Bool
	{
		return NativeScope.run(function(scope) {
			var ax = a.x; var ay = a.y; var aw = a.width; var ah = a.height;
			var bx = b.x; var by = b.y; var bw = b.width; var bh = b.height;
			var nativeA = scope.rectangle(ax, ay, aw, ah);
			var nativeB = scope.rectangle(bx, by, bw, bh);
			var result = switch (operation)
			{
				case 0: flightEnclosesRectangle(nativeA, nativeB);
				case 1: flightEqualsRectangle(nativeA, nativeB);
				case 2: flightIntersectsRectangle(nativeA, nativeB);
				default: throw "Invalid native Rectangle query";
			};
			return result;
		});
	}

	private static function binary(out:Rectangle, a:Rectangle, b:Rectangle,
		operation:Int):Void
	{
		NativeScope.run(function(scope) {
			var ax = a.x; var ay = a.y; var aw = a.width; var ah = a.height;
			var bx = b.x; var by = b.y; var bw = b.width; var bh = b.height;
			var nativeA = scope.rectangle(ax, ay, aw, ah);
			var nativeB = scope.rectangle(bx, by, bw, bh);
			var nativeOut = scope.rectangle(0, 0, 0, 0);
			switch (operation)
			{
				case 0: flightComputeRectangleIntersection(nativeOut, nativeA, nativeB);
				case 1: flightMergeRectangle(nativeOut, nativeA, nativeB);
				default: throw "Invalid native Rectangle operation";
			}
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function containsRectanglePointXY(source:Rectangle, x:Float, y:Float):Bool
	{
		return NativeScope.run(function(scope) {
			var native = from(scope, source);
			var result = flightContainsRectanglePointXy(native, x, y);
			return result;
		});
	}

	public static function enclosesRectangle(a:Rectangle, b:Rectangle):Bool
	{
		return query(a, b, 0);
	}

	public static function equalsRectangle(a:Rectangle, b:Rectangle):Bool
	{
		return query(a, b, 1);
	}

	public static function intersectsRectangle(a:Rectangle, b:Rectangle):Bool
	{
		return query(a, b, 2);
	}

	public static function computeRectangleIntersection(out:Rectangle, a:Rectangle, b:Rectangle):Void
	{
		binary(out, a, b, 0);
	}

	public static function mergeRectangle(out:Rectangle, a:Rectangle, b:Rectangle):Void
	{
		binary(out, a, b, 1);
	}

	public static function inflateRectangle(out:Rectangle, source:Rectangle, x:Float, y:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = from(scope, source);
			var nativeOut = from(scope, source);
			flightInflateRectangle(nativeOut, native, x, y);
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function offsetRectangle(out:Rectangle, source:Rectangle, x:Float, y:Float):Void
	{
		NativeScope.run(function(scope) {
			var native = from(scope, source);
			var nativeOut = from(scope, source);
			flightOffsetRectangle(nativeOut, native, x, y);
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function offsetRectangleByPoint(out:Rectangle, source:Rectangle, point:Point):Void
	{
		NativeScope.run(function(scope) {
			var x = point.x; var y = point.y;
			var native = from(scope, source);
			var nativePoint = scope.vector2(x, y);
			var nativeOut = from(scope, source);
			flightOffsetRectangleByPoint(nativeOut, native, nativePoint);
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function matrixTransformRectangle(out:Rectangle, matrix:Matrix, source:Rectangle):Void
	{
		NativeScope.run(function(scope) {
			var a = matrix.a; var b = matrix.b; var c = matrix.c; var d = matrix.d; var tx = matrix.tx; var ty = matrix.ty;
			var native = from(scope, source);
			var nativeMatrix = scope.matrix(a, b, c, d, tx, ty);
			var nativeOut = from(scope, source);
			flightMatrixTransformRectangle(nativeOut, nativeMatrix, native);
			copyTo(out, nativeOut);
			return 0;
		});
	}

	public static function getRectangleBottom(source:Rectangle):Float
	{
		return read(source, 0);
	}

	public static function setRectangleBottom(target:Rectangle, value:Float):Void
	{
		write(target, value, 0);
	}

	public static function getRectangleLeft(source:Rectangle):Float
	{
		return read(source, 1);
	}

	public static function setRectangleLeft(target:Rectangle, value:Float):Void
	{
		write(target, value, 1);
	}

	public static function getRectangleRight(source:Rectangle):Float
	{
		return read(source, 2);
	}

	public static function setRectangleRight(target:Rectangle, value:Float):Void
	{
		write(target, value, 2);
	}

	public static function getRectangleTop(source:Rectangle):Float
	{
		return read(source, 3);
	}

	public static function setRectangleTop(target:Rectangle, value:Float):Void
	{
		write(target, value, 3);
	}

	public static function getRectangleBottomRight(out:Point, source:Rectangle):Void
	{
		getPoint(out, source, 0);
	}

	public static function setRectangleBottomRight(target:Rectangle, point:Point):Void
	{
		setPoint(target, point, 0);
	}

	public static function getRectangleSize(out:Point, source:Rectangle):Void
	{
		getPoint(out, source, 1);
	}

	public static function setRectangleSize(target:Rectangle, point:Point):Void
	{
		setPoint(target, point, 1);
	}

	public static function getRectangleTopLeft(out:Point, source:Rectangle):Void
	{
		getPoint(out, source, 2);
	}

	public static function setRectangleTopLeft(target:Rectangle, point:Point):Void
	{
		setPoint(target, point, 2);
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

	public function matrix(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):FlightMatrix
	{
		var value = flightCreateMatrix(a, b, c, d, tx, ty);
		releases.push(() -> flightFreeMatrix(value));
		return value;
	}

	public function rectangle(x:Float, y:Float, width:Float, height:Float):FlightRectangle
	{
		var value = flightCreateRectangle(x, y, width, height);
		releases.push(() -> flightFreeRectangle(value));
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
