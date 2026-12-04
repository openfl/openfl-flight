import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.SpreadMethod;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class StageScale9GradientFixture
{
	public static function add(root:DisplayObjectContainer, x:Float, y:Float):Void
	{
		addLinear(root, x, y, false, false);
	}

	public static function addSpread(root:DisplayObjectContainer, x:Float, y:Float, skewed:Bool = false):Void
	{
		addLinear(root, x, y, true, skewed);
	}

	private static function addLinear(root:DisplayObjectContainer, x:Float, y:Float, useSpread:Bool, skewed:Bool):Void
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		for (row in 0...2)
		{
			final top = row * 4;
			shape.graphics.beginFill(0xCCCC00);
			shape.graphics.drawRect(0, top, 5, 3);
			shape.graphics.endFill();
			final matrix = new Matrix();
			var spread:SpreadMethod = PAD;
			if (useSpread)
			{
				matrix.createGradientBox(4, 3, skewed ? 0.37 : 0.0, 6, top);
				if (skewed) matrix.c -= 0.00045;
				spread = row == 0 ? REPEAT : REFLECT;
			}
			else
				matrix.createGradientBox(5, 3, row * Math.PI, 5, top);
			shape.graphics.beginGradientFill(LINEAR, [0xFF0000, 0x0000FF], [1, 1], [0, 255], matrix, spread);
			shape.graphics.drawRect(5, top, 5, 3);
			shape.graphics.endFill();
			shape.graphics.beginFill(0x00CCCC);
			shape.graphics.drawRect(10, top, 5, 3);
			shape.graphics.endFill();
		}
		shape.scaleX = 2;
		shape.scale9Grid = new Rectangle(5, 2, 5, 3);
		root.addChild(shape);
	}

	public static function addRadial(root:DisplayObjectContainer, x:Float, y:Float):Void
	{
		final shape = new Shape();
		shape.x = x;
		shape.y = y;
		shape.graphics.beginFill(0xCCCC00);
		shape.graphics.drawRect(0, 0, 5, 12);
		shape.graphics.endFill();
		final matrix = new Matrix();
		matrix.createGradientBox(10, 10, 0.4, 2, 1);
		shape.graphics.beginGradientFill(RADIAL, [0xFF3300, 0x0044FF], [1, 1], [0, 255], matrix, PAD, RGB, -0.45);
		shape.graphics.drawRect(5, 0, 5, 12);
		shape.graphics.endFill();
		shape.graphics.beginFill(0x00CCCC);
		shape.graphics.drawRect(10, 0, 5, 12);
		shape.graphics.endFill();
		shape.scaleX = 2;
		shape.scaleY = 1.5;
		shape.scale9Grid = new Rectangle(5, 4, 5, 4);
		root.addChild(shape);
	}
}
