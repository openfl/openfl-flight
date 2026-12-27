import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;

class NativeCairoCachedButtonProbe
{
	private static final background = 0x17293D;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final neutral = Sys.args().contains("--neutral");
		final hardware = Sys.args().contains("--hardware");
		final calls:Array<String> = [];
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			populate(root, neutral, calls, null);
			final pixels = new BitmapData(56, 42, false, 0xFF000000 | background);
			pixels.draw(root);
			final expected = neutral ? 0x9B4526 : 0x26459B;
			if (pixels.getPixel(20, 19) != expected || pixels.getPixel(16, 19) != background)
				throw "A cached button did not draw the masked active state into BitmapData.";
			Sys.println("PASS Cairo cached button BitmapData.draw pixels");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo cached button", width: 56, height: 42, context: {hardware: hardware}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if ((window.context.type == "cairo") == hardware) throw "Unexpected cached button render context.";
		final stage = window.stage;
		stage.color = background;
		final button = populate(stage, neutral, calls, window.context.cairo);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!neutral && !hardware && frame >= 2 && frame <= 6)
			{
				final expected = frame == 3 ? "" : "state|button image|button screen";
				final actual = calls.join("|");
				if (actual != expected) throw 'Unexpected cached button callbacks in frame ${frame - 1}. $actual';
			}
			calls.resize(0);
			switch (frame)
			{
				case 3: paint(cast button.upState, 0x345AB7);
				case 4: button.upState.x += 4;
				case 5: button.upState = makeState(button.x, button.y, 0xA65B39, 11, calls);
				case 6: Sys.println("OPENFL_CAIRO_CACHED_BUTTON_READY");
				default:
			}
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, neutral:Bool, calls:Array<String>, screen:Dynamic):SimpleButton
	{
		final button = new SimpleButton(makeState(12, 13, 0x9B4526, 3, calls));
		button.x = 12;
		button.y = 13;
		button.cacheAsBitmap = true;
		if (!neutral) button.filters = [new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		])];
		root.addChild(button);
		final mask = new Shape();
		mask.graphics.beginFill(0);
		mask.graphics.drawRect(18, 17, 15, 11);
		mask.graphics.endFill();
		root.addChild(mask);
		button.mask = mask;
		button.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			if (event.objectMatrix.tx != button.x || event.objectMatrix.ty != button.y) throw "Unexpected cached button matrix.";
			final renderer:CairoRenderer = cast event.renderer;
			calls.push(renderer.cairo == screen ? "button screen" : "button image");
		});
		return button;
	}

	private static function makeState(x:Float, y:Float, color:Int, offset:Int, calls:Array<String>):Shape
	{
		final state = new Shape();
		state.x = offset;
		state.y = 3;
		paint(state, color);
		state.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			if (event.objectMatrix.tx != x + state.x || event.objectMatrix.ty != y + state.y) throw "Unexpected cached state matrix.";
			calls.push("state");
		});
		return state;
	}

	private static function paint(state:Shape, color:Int):Void
	{
		state.graphics.clear();
		state.graphics.beginFill(color);
		state.graphics.drawRect(0, 0, 14, 12);
		state.graphics.endFill();
	}
}
