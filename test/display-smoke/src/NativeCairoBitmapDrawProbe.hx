import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.CairoRenderer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class NativeCairoBitmapDrawProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final withColor = Sys.args().contains("--color");
		final withMasks = Sys.args().contains("--mask");
		final withScroll = withMasks || Sys.args().contains("--scroll");
		final withScale9 = Sys.args().contains("--scale9");
		final withGraphics = withColor || withScroll || withScale9 || Sys.args().contains("--graphics");
		final parent = new Sprite();
		parent.x = 15;
		parent.y = 20;
		final source = new Sprite();
		source.x = 3;
		source.y = 5;
		if (withScroll) source.scrollRect = new Rectangle(1, 1, 6, 5);
		parent.addChild(source);
		final first = new Bitmap(new BitmapData(5, 4, false, 0xFF214063));
		first.x = 1;
		first.y = 2;
		source.addChild(first);
		final last = new Bitmap(new BitmapData(3, 2, false, 0xFFABCDEF));
		last.x = 3;
		last.y = 3;
		source.addChild(last);
		final hidden = new Sprite();
		hidden.visible = false;
		hidden.addEventListener(RenderEvent.RENDER_CAIRO, _ -> throw "A hidden child received a Cairo draw callback.");
		source.addChild(hidden);
		final trace:Array<String> = [];
		final lines:Array<String> = [];
		var clear = false;
		if (withGraphics)
		{
			source.graphics.beginFill(0x654021);
			source.graphics.drawRect(0, 0, 3, 2);
			source.graphics.endFill();
			final shape = new Shape();
			shape.x = 5;
			shape.y = 2;
			if (withScroll) shape.scrollRect = new Rectangle(1, 0, 2, 2);
			shape.graphics.beginFill(0x406020);
			shape.graphics.drawRect(0, 0, 3, 3);
			shape.graphics.endFill();
			if (withScale9)
			{
				shape.graphics.beginFill(0xC06020);
				shape.graphics.drawRect(1, 0, 1, 3);
				shape.graphics.endFill();
				shape.scaleX = 2;
				shape.scale9Grid = new Rectangle(1, 1, 1, 1);
			}
			shape.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
				final matrix = event.objectMatrix;
				if (withScale9 && matrix.a != 2) throw "The Cairo callback lost the shape scale.";
				trace.push('shape ${matrix.tx},${matrix.ty} ${event.allowSmoothing}');
				final renderer = cast(event.renderer, CairoRenderer);
				renderer.applyMatrix(matrix);
				renderer.cairo.setSourceRGBA(0.2, 0.4, 0.8, 0.5);
				renderer.cairo.rectangle(1, 1, 1, 1);
				renderer.cairo.fill();
			});
			source.addChildAt(shape, 2);
			if (withMasks)
			{
				final relativeMask = new Shape();
				relativeMask.x = 4;
				relativeMask.y = 2;
				relativeMask.graphics.beginFill(0);
				relativeMask.graphics.moveTo(1, 0);
				relativeMask.graphics.curveTo(4, 0, 4, 3);
				relativeMask.graphics.lineTo(1, 3);
				relativeMask.graphics.lineTo(1, 0);
				relativeMask.graphics.endFill();
				relativeMask.addEventListener(RenderEvent.RENDER_CAIRO, _ -> throw "A mask received a drawing callback.");
				source.addChild(relativeMask);
				shape.mask = relativeMask;

				final detachedMask = new Shape();
				detachedMask.x = 2;
				detachedMask.y = 4;
				detachedMask.graphics.drawRoundRect(0, 0, 7, 5, 2, 2);
				detachedMask.graphics.drawCircle(1, 1, 0.5);
				source.mask = detachedMask;
			}
		}
		source.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			trace.push('root ${matrix.tx},${matrix.ty} ${event.allowSmoothing}');
			final renderer = cast(event.renderer, CairoRenderer);
			renderer.applyMatrix(matrix);
			renderer.cairo.setSourceRGB(0.8, 0.2, 0.4);
			renderer.cairo.rectangle(0.25, 0.5, 7.75, 6.5);
			renderer.cairo.fill();
		});
		first.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			trace.push('first ${matrix.tx},${matrix.ty} ${event.allowSmoothing}');
			final renderer = cast(event.renderer, CairoRenderer);
			renderer.applyMatrix(matrix);
			renderer.cairo.setOperator(clear ? 0 : 2);
			renderer.cairo.setSourceRGB(0.9, 0.8, 0.1);
			renderer.cairo.rectangle(0, 0, 2, 1);
			renderer.cairo.fill();
		});
		last.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			trace.push('last ${matrix.tx},${matrix.ty} ${event.allowSmoothing}');
		});
		for (operation in ["over-smooth", "over-pixel", "clear"])
		{
			clear = operation == "clear";
			trace.resize(0);
			final output = new BitmapData(withScale9 ? 16 : 12, 10, true, 0xFF304050);
			final color = withColor ? new ColorTransform(0.8, 0.5, 1, 0.75, 17, 11, 2, 7) : null;
			final blend = withColor ? BlendMode.MULTIPLY : null;
			output.draw(source, new Matrix(1, 0, 0, 1, 2, 1), color, blend, new Rectangle(1, 1, withScale9 ? 14 : 9, 7),
				operation == "over-smooth");
			lines.push(operation + " " + trace.join("|"));
			for (y in 0...output.height)
			{
				final row = [for (x in 0...output.width) StringTools.hex(output.getPixel32(x, y), 8)];
				lines.push(row.join(" "));
			}
			output.dispose();
		}
		final result = lines.join("\n") + "\n";
		Sys.print(result);
		#if !harness_capture
		final expected = withScale9 ? "fae1c7fed70ed802f43a83a3c627961e863428234c6413c002dce389e31df6e7"
			: withColor && withMasks ? "d6d02f4205306758d1080bd360fe299202d8328cede70de9f1ca08ad99247fc2"
			: withColor && withScroll ? "1ab30bbd5baa9b2d42aa6cfbffb4bd448a26d2ec86ad9358680c8535d0c1e157"
			: withColor ? "06bcb1d8c50605e303385a466833bbf3221b97504065e4137b2ff52f7e97f176"
			: withMasks ? "207afeaa2fba7e16d49b1a7517e109ea544a111a260703ac012c295dba7a6857"
			: withScroll ? "9b2d91c15a289ae7b1ff8e102da3955f4d89c6549686cd378aa9c93dc257ebc0"
			: withGraphics ? "13f398495ecad90280b2a18eb9b0b447b01b70fb4f7a4d69e2abffb4250e24b2"
			: "bc944e44cdaf33f7bbbaf91c71dd9e6019678ee9643bde3e2ab2d66dbf4c9a6b";
		if (haxe.crypto.Sha256.encode(result) != expected)
			throw "Cairo software bitmap callback order or pixels differ from the OpenFL 9.5.2 reference.";
		#end
	}
}
