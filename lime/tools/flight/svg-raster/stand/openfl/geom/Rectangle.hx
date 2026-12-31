package openfl.geom;

class Rectangle
{
	public var x:Float;
	public var y:Float;
	public var width:Float;
	public var height:Float;
	public var left(get, set):Float;
	public var right(get, set):Float;
	public var top(get, set):Float;
	public var bottom(get, set):Float;

	public function new(x:Float = 0, y:Float = 0, width:Float = 0, height:Float = 0)
	{
		this.x = x;
		this.y = y;
		this.width = width;
		this.height = height;
	}

	public function clone():Rectangle return new Rectangle(x, y, width, height);

	public function union(toUnion:Rectangle):Rectangle
	{
		if (width == 0 || height == 0) return toUnion.clone();
		if (toUnion.width == 0 || toUnion.height == 0) return clone();
		final x0 = Math.min(x, toUnion.x), y0 = Math.min(y, toUnion.y);
		return new Rectangle(x0, y0, Math.max(right, toUnion.right) - x0, Math.max(bottom, toUnion.bottom) - y0);
	}

	public function contains(x:Float, y:Float):Bool return x >= this.x && y >= this.y && x < right && y < bottom;

	public function inflate(dx:Float, dy:Float):Void
	{
		x -= dx;
		y -= dy;
		width += dx * 2;
		height += dy * 2;
	}

	function get_left():Float return x;
	function set_left(value:Float):Float { width -= value - x; return x = value; }
	function get_right():Float return x + width;
	function set_right(value:Float):Float { width = value - x; return value; }
	function get_top():Float return y;
	function set_top(value:Float):Float { height -= value - y; return y = value; }
	function get_bottom():Float return y + height;
	function set_bottom(value:Float):Float { height = value - y; return value; }
}
