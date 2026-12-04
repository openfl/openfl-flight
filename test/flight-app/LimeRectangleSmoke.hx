import lime.math.Rectangle;
import lime.math.Vector2;

class LimeRectangleSmoke
{
	static function main():Void
	{
		final bounds = new Rectangle(2.5, 3, 8, 12);
		check(bounds.contains(2.5, 3) && !bounds.contains(10.5, 3), "point edges");
		check(bounds.containsVector(new Vector2(4, 8)), "vector containment");
		check(bounds.containsRect(bounds.clone()), "equal rectangle");
		check(!bounds.containsRect(new Rectangle(2.5, 3)) && bounds.containsRect(new Rectangle(3, 4)), "empty containment");
		check(!bounds.intersects(new Rectangle(10.5, 3, 1, 1)), "touching rectangles");

		final result = new Rectangle();
		final overlap = new Rectangle(7.5, 12, 7, 7);
		check(bounds.intersection(overlap, result) == result && result.equals(new Rectangle(7.5, 12, 3, 3)), "intersection result");
		check(bounds.intersection(new Rectangle(30, 30), result).equals(new Rectangle()), "empty intersection");
		check(bounds.union(overlap, result) == result && result.equals(new Rectangle(2.5, 3, 12, 16)), "union result");
		check(bounds.union(new Rectangle(30, 30, 0, 5)).equals(bounds), "empty union");

		bounds.left = 4.5;
		bounds.top = 5;
		check(bounds.bottomRight.equals(new Vector2(10.5, 15)), "left and top preserve the opposite corner");
		bounds.bottomRight = new Vector2(11.5, 17);
		check(bounds.size.equals(new Vector2(7, 12)), "bottom right adjusts size");
		bounds.topLeft = new Vector2(1.5, 2);
		bounds.inflateVector(new Vector2(2, 1));
		bounds.offsetVector(new Vector2(1, 3));
		check(bounds.equals(new Rectangle(0.5, 4, 11, 14)), "vector mutations");
		final point = bounds.topLeft;
		point.x = 90;
		check(bounds.x == 0.5, "independent returned vector");
		bounds.setEmpty();
		check(bounds.isEmpty() && bounds.equals(new Rectangle()), "set empty");
		trace("PASS Lime Rectangle");
	}

	static function check(passed:Bool, label:String):Void
	{
		if (!passed) throw label;
	}
}
