import openfl.display.GraphicsPath;
import openfl.display.GraphicsPathCommand;
import openfl.display.Shape;
import openfl.geom.Rectangle;

class GraphicsRoundedPathProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final shape = new Shape();
		final graphics = shape.graphics;
		graphics.beginFill(0xFF0000);
		graphics.drawRoundRectComplex(10, 20, 12, 8, 2, 3, 1, 4);
		graphics.lineTo(28, 24);
		final records = graphics.readGraphicsData(false);
		final prefix = #if (js && html5) 1 #else 0 #end;
		#if (js && html5)
		final pen:GraphicsPath = cast records[0];
		if (pen.commands.length != 1 || pen.commands[0] != GraphicsPathCommand.MOVE_TO || pen.data[0] != 0 || pen.data[1] != 0)
			throw "The HTML5 graphics path must start at the origin.";
		#end
		if (records.length != prefix + 2 || !(records[prefix + 1] is GraphicsPath))
			throw 'Rounded corners returned ${[for (record in records) Type.getClassName(Type.getClass(record))]} instead of a fill and a path.';
		final path:GraphicsPath = cast records[prefix + 1];
		final commands:Array<GraphicsPathCommand> = [MOVE_TO, CURVE_TO, CURVE_TO, LINE_TO, CURVE_TO, CURVE_TO, LINE_TO, CURVE_TO,
			CURVE_TO, LINE_TO, CURVE_TO, CURVE_TO, LINE_TO, LINE_TO];
		if (path.commands.length != commands.length) throw "The complex rounded rectangle produced the wrong commands.";
		for (index in 0...commands.length)
			if (path.commands[index] != commands[index]) throw 'Unexpected path command at index $index.';
		if (path.data[0] != 22 || path.data[1] != 24 || path.data[path.data.length - 4] != 22 || path.data[path.data.length - 3] != 24
			|| path.data[path.data.length - 2] != 28 || path.data[path.data.length - 1] != 24)
			throw "The corner path must close at the original pen position before the following line.";

		graphics.clear();
		graphics.beginFill(0xFF0000);
		graphics.drawRoundRectComplex(10, 20, -12, 8, 2, 3, 1, 4);
		graphics.drawRoundRectComplex(10, 20, 12, 0, 2, 3, 1, 4);
		if (graphics.readGraphicsData(false).length != prefix + 1 || !shape.getBounds(shape).isEmpty())
			throw "Nonpositive dimensions must leave the graphics empty.";

		graphics.drawRect(10, 20, 30, 40);
		graphics.moveTo(-100, 200);
		graphics.endFill();
		final replay = new Shape();
		replay.graphics.drawGraphicsData(graphics.readGraphicsData(false));
		final bounds = new Rectangle(10, 20, 30, 40);
		if (!shape.getBounds(shape).equals(bounds) || !replay.getBounds(replay).equals(bounds))
			throw "Isolated pen moves must preserve bounds when replaying Graphics data.";
		#if js
		js.Browser.document.body.dataset.roundedGraphicsPath = "pass";
		#else
		Sys.println("PASS Graphics complex rounded rectangle path");
		#end
	}
}
