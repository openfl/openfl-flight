import openfl.display.Graphics;
import openfl.display.JointStyle;
import openfl.display.Shape;

class GraphicsBoundsProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		check("late stroke", [0, 0, 29, 29], graphics -> {
			graphics.beginFill(0xFFFFFF);
			graphics.drawRect(0, 0, 6, 6);
			graphics.lineStyle(6);
			graphics.drawRect(20, 20, 6, 6);
		});
		check("miter padding", [4, 6, 16, 16], graphics -> {
			graphics.lineStyle(5, 0, 1, false, NORMAL, ROUND, JointStyle.MITER);
			graphics.drawCircle(12, 14, 3);
		});
		check("invalid primitive dimensions", [0, 0, 0, 0], graphics -> {
			graphics.beginFill(0xFFFFFF);
			graphics.drawCircle(12, 14, -5);
			graphics.drawEllipse(12, 14, -5, 5);
			graphics.drawRoundRect(12, 14, 0, 0, 3);
		});
		check("signed rectangle dimensions", [2, 3, 10, 9], graphics -> {
			graphics.lineStyle(3);
			graphics.drawRect(10, 10, -6, -5);
		});
		check("invalid line endpoint", [4, 3, 4, 4], graphics -> {
			graphics.lineStyle(2);
			graphics.moveTo(7, 4);
			graphics.lineTo(Math.NaN, 2);
			graphics.lineTo(5, 6);
		});
		check("cubic extrema", [2, 5.88794198438908, 14.24, 18.4618251407258], graphics -> {
			graphics.lineStyle(3);
			graphics.moveTo(12, 18);
			graphics.cubicCurveTo(20, -10, 4, 30, 4, 21);
		});
		check("quadratic extrema", [2, 5.70212765957447, 21, 17.2978723404255], graphics -> {
			graphics.lineStyle(3);
			graphics.moveTo(21, 18);
			graphics.curveTo(11, -4, 4, 21);
		});
		#if js
		js.Browser.document.body.dataset.graphicsBounds = "pass";
		#else
		Sys.println("PASS Graphics command-time bounds and stroke padding");
		#end
	}

	static function check(label:String, expected:Array<Float>, draw:Graphics->Void):Void
	{
		final shape = new Shape();
		draw(shape.graphics);
		final copy = new Shape();
		copy.graphics.copyFrom(shape.graphics);
		for (candidate in [shape, copy])
		{
			final bounds = candidate.getBounds(candidate);
			final actual = [bounds.x, bounds.y, bounds.width, bounds.height];
			for (index in 0...actual.length)
				if (!Math.isFinite(actual[index]) || Math.abs(actual[index] - expected[index]) > 1e-6)
					throw 'Incorrect bounds for $label. Expected $expected, got $actual.';
		}
	}
}
