import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.geom.Matrix;

class StageSamplingFixture
{
	private final shape = new Shape();
	private final bitmap = new BitmapData(2, 2, false, 0xFFFF0000);

	public function new(root:DisplayObjectContainer)
	{
		bitmap.setPixel(1, 0, 0x0000FF);
		bitmap.setPixel(1, 1, 0x0000FF);
		shape.x = 54;
		shape.y = 44;
		root.addChild(shape);
		draw(true);
	}

	public function draw(smooth:Bool):Void
	{
		shape.graphics.clear();
		shape.graphics.beginBitmapFill(bitmap, new Matrix(16, 0, 0, 8), false, smooth);
		shape.graphics.drawRect(0, 0, 32, 8);
		shape.graphics.endFill();
	}
}
