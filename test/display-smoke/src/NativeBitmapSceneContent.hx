import flight.FlightNode;
import openfl.display._internal.BitmapSpriteTexture;
import openfl.display._internal.BitmapStorage;

class NativeBitmapSceneContent
{
	public static function addBitmap(root:FlightNode, x:Int, y:Int, width:Int, height:Int, color:Int):Void
	{
		var bitmap = BitmapStorage.createPremultiplied(width, height, (color << 8) | 0xFF);
		var sprite = flight.Scene2D.createSprite();
		BitmapSpriteTexture.assign(sprite, bitmap, false);
		BitmapStorage.dispose(bitmap);

		var matrix = flight.Geometry.createMatrix(1, 0, 0, 1, x, y);
		flight.Node.setNodeLocalMatrix(sprite, matrix);
		flight.Geometry.freeMatrix(matrix);
		FlightNode.freeNullable(flight.Node.addNodeChild(root, sprite));
		sprite.free();
	}
}
