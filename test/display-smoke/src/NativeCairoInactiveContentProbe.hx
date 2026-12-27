import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.InteractiveObject;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.ShaderFilter;
import openfl.media.Video;

class NativeCairoInactiveContentProbe
{
	private static final background = 0x172839;
	private static final swap:Array<Float> = [
		0, 0, 1, 0, 0,
		0, 1, 0, 0, 7,
		1, 0, 0, 0, 0,
		0, 0, 0, 1, 0
	];

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final reference = Sys.args().contains("--reference");
		final matrix:Array<Float> = reference ? swap.copy() : [0];
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			populate(root, matrix, false, () -> {});
			final result = new BitmapData(64, 42, false, 0xFF000000 | background);
			result.draw(root);
			final expected = reference ? 0x957528 : 0x286E95;
			if (result.getPixel(14, 14) != expected || result.getPixel(49, 20) != 0xD05A26 || result.getPixel(33, 13) != background)
				throw "An inactive filter or Video changed the Cairo draw.";
			Sys.println("PASS Cairo inactive content BitmapData.draw pixels");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo inactive content", width: 64, height: 42, context: {hardware: false}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = background;
		var bakes = 0;
		populate(stage, matrix, !reference, () -> bakes++);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!reference && frame >= 2 && frame <= 5)
			{
				final expected = frame == 2 || frame == 3 ? 1 : frame - 2;
				if (bakes != expected) throw 'Unexpected color-matrix cache bakes in frame $frame. Expected $expected, got $bakes.';
			}
			if (!reference) switch (frame)
			{
				case 3:
					for (i in 0...swap.length) matrix[i] = i == 9 ? 0 : swap[i];
				case 4: matrix[9] = swap[9];
				default:
			}
			if (frame == 5) Sys.println("OPENFL_CAIRO_INACTIVE_CONTENT_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, matrix:Array<Float>, nested:Bool, onBake:Void->Void):Void
	{
		final parent = new Sprite();
		parent.cacheAsBitmap = nested;
		root.addChild(parent);
		final group = new Sprite();
		group.x = 9;
		group.y = 10;
		group.filters = [new ShaderFilter(null), new ColorMatrixFilter(matrix), new BitmapFilter()];
		parent.addChild(group);
		final artwork = new Shape();
		artwork.graphics.beginFill(0x286E95);
		artwork.graphics.drawRect(0, 0, 17, 14);
		artwork.graphics.endFill();
		artwork.addEventListener(RenderEvent.RENDER_CAIRO, _ -> onBake());
		group.addChild(artwork);
		final overlay = new Sprite();
		overlay.x = 43;
		overlay.y = 16;
		overlay.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(event.objectMatrix);
			renderer.cairo.setSourceRGB(208 / 255, 90 / 255, 38 / 255);
			renderer.cairo.rectangle(0, 0, 11, 9);
			renderer.cairo.fill();
		});
		root.addChild(overlay);
		for (placeholder in ([new InteractiveObject(), new EmptyDisplayObject()] : Array<DisplayObject>))
		{
			placeholder.opaqueBackground = 0xB349B8;
			placeholder.addEventListener(RenderEvent.RENDER_CAIRO, _ -> throw "An object without a Cairo drawable type delivered a callback.");
			root.addChild(placeholder);
		}
		final video = new Video(25, 19);
		video.x = 30;
		video.y = 8;
		video.opaqueBackground = 0xEE44BB;
		video.addEventListener(RenderEvent.RENDER_CAIRO, _ -> throw "A Video with no frame delivered a Cairo callback.");
		root.addChild(video);
	}
}

private class EmptyDisplayObject extends DisplayObject
{
	public function new()
	{
		super();
	}
}
