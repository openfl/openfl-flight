import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display._internal.DrawCommandBuffer;
import openfl.display._internal.DrawCommandReader;
import openfl.display._internal.DrawCommandType;
import openfl.geom.Matrix;

class GraphicsCommandBufferProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final commands = new DrawCommandBuffer();
		final bitmap = new BitmapData(1, 1, false, 0xFF224466);
		final matrix = new Matrix();
		commands.beginBitmapFill(bitmap, matrix, false, true);
		commands.moveTo(3, 4);
		final copy = commands.copy();
		if (copy.types != commands.types) throw "An empty copy must share the command stream.";
		copy.lineTo(8, 9);
		if (copy.types == commands.types || copy.length != 3 || commands.length != 2)
			throw "Writing to the command copy must detach its backing arrays.";
		final reader = new DrawCommandReader(copy);
		final fill = reader.readBeginBitmapFill();
		if (fill.bitmap != bitmap || fill.matrix != matrix || fill.repeat || !fill.smooth)
			throw "Copy-on-write must retain the same command arguments.";
		if (reader.readMoveTo().x != 3 || reader.readLineTo().x != 8) throw "Unexpected coordinates after detaching the copy.";

		final points = new DrawCommandBuffer();
		points.moveTo(10, 20);
		points.moveTo(30, 40);
		final cursor = new DrawCommandReader(points);
		final view = cursor.readMoveTo();
		if (view.x != 10 || view.y != 20) throw "The reader missed the first move.";
		cursor.readMoveTo();
		if (view.x != 30 || view.y != 40) throw "Reader views must follow the active cursor.";
		cursor.reset();
		if (cursor.readMoveTo().x != 30) throw "Reset must preserve the previous-command advance.";

		final effects = new DrawCommandBuffer();
		effects.overrideBlendMode(BlendMode.ADD);
		effects.overrideMatrix(matrix);
		final effectReader = new DrawCommandReader(effects);
		effectReader.skip(DrawCommandType.OVERRIDE_BLEND_MODE);
		if (effectReader.readOverrideMatrix().matrix != matrix) throw "Skipping an override must advance the object stream.";

		final blendedMove = new DrawCommandBuffer();
		blendedMove.overrideBlendMode(BlendMode.ADD);
		blendedMove.moveTo(3, 4);
		final appended = new DrawCommandBuffer();
		appended.beginFill(0x224466, 1);
		appended.append(blendedMove);
		if (appended.length != 2 || appended.types[1] != DrawCommandType.MOVE_TO)
			throw "A nonempty append must omit the blend override.";

		#if js
		js.Browser.document.body.dataset.graphicsCommandBuffer = "pass";
		#else
		Sys.println("PASS Graphics typed command buffer and reader");
		#end
	}
}
