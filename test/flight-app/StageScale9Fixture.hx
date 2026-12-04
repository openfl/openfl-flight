import openfl.Vector;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.geom.Rectangle;

class StageScale9Fixture
{
	public static function add(root:DisplayObjectContainer, x:Float, y:Float):Void
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(0xFF4433);
		shape.graphics.drawRect(1, 1, 4, 4);
		shape.graphics.endFill();
		final rectanglePath = Vector.ofArray([1, 2, 2, 2, 2]);
		for (band in 0...2)
		{
			final left = 5.0 + 4 * band;
			final right = left + 4;
			shape.graphics.beginFill(band == 0 ? 0x44CC55 : 0x3366FF);
			shape.graphics.drawPath(rectanglePath, Vector.ofArray([left, 1.0, right, 1.0, right, 5.0, left, 5.0, left, 1.0]));
			shape.graphics.endFill();
		}
		shape.scaleX = shape.scaleY = 2;
		shape.scale9Grid = new Rectangle(5, 2, 4, 2);
		root.addChild(shape);
		if (!shape.getBounds(root).equals(new Rectangle(x + 2, y + 2, 24, 8)) || !shape.hitTestPoint(x + 3, y + 5, true))
			throw "scale9Grid changed the shape bounds or point hit.";

		final circle = new Shape();
		circle.x = x + 28;
		circle.y = y;
		circle.graphics.beginFill(0xDD8844);
		circle.graphics.drawCircle(3, 3, 3);
		circle.graphics.endFill();
		circle.scaleX = 2;
		circle.scaleY = 1.5;
		circle.scale9Grid = new Rectangle(2, 2, 2, 2);
		root.addChild(circle);

		final shrinking = new Shape();
		shrinking.x = x + 40;
		shrinking.y = y;
		final colors = [0xFF4433, 0x44CC55, 0x3366FF];
		for (band in 0...3)
		{
			shrinking.graphics.beginFill(colors[band]);
			shrinking.graphics.drawRect(band * 4, 1, 4, 8);
			shrinking.graphics.endFill();
		}
		shrinking.scaleX = 0.5;
		shrinking.scale9Grid = new Rectangle(4, 2, 4, 4);
		root.addChild(shrinking);
	}
}
