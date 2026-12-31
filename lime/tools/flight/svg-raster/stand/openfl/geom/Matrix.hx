package openfl.geom;

class Matrix
{
	public var a:Float;
	public var b:Float;
	public var c:Float;
	public var d:Float;
	public var tx:Float;
	public var ty:Float;

	public function new(a:Float = 1, b:Float = 0, c:Float = 0, d:Float = 1, tx:Float = 0, ty:Float = 0)
	{
		setTo(a, b, c, d, tx, ty);
	}

	public function setTo(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		this.a = a;
		this.b = b;
		this.c = c;
		this.d = d;
		this.tx = tx;
		this.ty = ty;
	}

	public function clone():Matrix return new Matrix(a, b, c, d, tx, ty);

	public function copyFrom(other:Matrix):Void setTo(other.a, other.b, other.c, other.d, other.tx, other.ty);

	public function identity():Void setTo(1, 0, 0, 1, 0, 0);

	// this = this * m: this transform, then m (as OpenFL's Matrix.concat)
	public function concat(m:Matrix):Void
	{
		setTo(a * m.a + b * m.c, a * m.b + b * m.d, c * m.a + d * m.c, c * m.b + d * m.d, tx * m.a + ty * m.c + m.tx,
			tx * m.b + ty * m.d + m.ty);
	}

	public function invert():Matrix
	{
		final det = a * d - b * c;
		if (det == 0)
		{
			setTo(0, 0, 0, 0, -tx, -ty);
			return this;
		}
		final na = d / det, nb = -b / det, nc = -c / det, nd = a / det;
		setTo(na, nb, nc, nd, -(na * tx + nc * ty), -(nb * tx + nd * ty));
		return this;
	}

	public function rotate(theta:Float):Void
	{
		final cos = Math.cos(theta), sin = Math.sin(theta);
		concat(new Matrix(cos, sin, -sin, cos, 0, 0));
	}

	public function scale(sx:Float, sy:Float):Void concat(new Matrix(sx, 0, 0, sy, 0, 0));

	public function translate(dx:Float, dy:Float):Void
	{
		tx += dx;
		ty += dy;
	}

	public function createBox(scaleX:Float, scaleY:Float, rotation:Float = 0, tx:Float = 0, ty:Float = 0):Void
	{
		final cos = Math.cos(rotation), sin = Math.sin(rotation);
		setTo(scaleX * cos, scaleY * sin, -scaleX * sin, scaleY * cos, tx, ty);
	}

	// OpenFL: the box maps Flash's 1638.4-unit gradient square onto width x height
	public function createGradientBox(width:Float, height:Float, rotation:Float = 0, tx:Float = 0, ty:Float = 0):Void
	{
		final cos = Math.cos(rotation), sin = Math.sin(rotation);
		setTo(cos * width / 1638.4, sin * height / 1638.4, -sin * width / 1638.4, cos * height / 1638.4, tx + width / 2,
			ty + height / 2);
	}

	public function transformPoint(p:Point):Point return new Point(a * p.x + c * p.y + tx, b * p.x + d * p.y + ty);

	public function deltaTransformPoint(p:Point):Point return new Point(a * p.x + c * p.y, b * p.x + d * p.y);
}
