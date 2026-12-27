import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;

class NativeCairoSharedButtonProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo shared button", width: 66, height: 36, context: {hardware: false}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		#if !harness_capture
		checkSharedAncestorColor();
		#end
		window.stage.color = 0x243648;
		final root = new Sprite();
		final shared = new Shape();
		shared.graphics.beginFill(0x44B886, 0.5);
		shared.graphics.drawRect(0, 0, 13, 10);
		shared.graphics.endFill();
		shared.x = 2;
		shared.y = 3;
		final first = new SimpleButton(shared);
		first.x = 7;
		first.y = 8;
		root.addChild(first);
		final second = new SimpleButton(shared);
		second.x = 28;
		second.y = 8;
		root.addChild(second);
		final reparented = Sys.args().contains("--reparent");
		if (reparented)
		{
			final holder = new Sprite();
			holder.x = 50;
			holder.y = 8;
			holder.addChild(shared);
			root.addChild(holder);
		}
		final calls:Array<String> = [];
		final expectedCalls = reparented ? "state@30,11|first|state@30,11|second|state@30,11|overlay"
			: "state@30,11|first|state@30,11|second|overlay";
		var stagePasses = 0;
		shared.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			calls.push('state@' + event.objectMatrix.tx + ',' + event.objectMatrix.ty);
		});
		first.addEventListener(RenderEvent.RENDER_CAIRO, _ -> calls.push("first"));
		second.addEventListener(RenderEvent.RENDER_CAIRO, _ -> calls.push("second"));
		final overlay = new Sprite();
		overlay.x = 7;
		overlay.y = 23;
		root.addChild(overlay);
		overlay.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			calls.push("overlay");
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(event.objectMatrix);
			renderer.cairo.setSourceRGB(0.8, 0.4, 0.2);
			renderer.cairo.rectangle(0, 0, 10, 8);
			renderer.cairo.fill();
			if (root.stage != null)
			{
				checkCalls(calls, expectedCalls);
				stagePasses++;
			}
		});
		final bitmap = new BitmapData(66, 36, false, 0xFF243648);
		bitmap.draw(root);
		checkCalls(calls, expectedCalls);
		final sharedColor = reparented ? 0x40A77E : 0x3C9776;
		if (bitmap.getPixel(11, 14) != 0x243648 || bitmap.getPixel(32, 14) != sharedColor || bitmap.getPixel(54, 14) != 0x243648
			|| bitmap.getPixel(9, 26) != 0xCC6633)
			throw "Unexpected shared button pixels in BitmapData.draw.";
		bitmap.dispose();
		window.stage.addChild(root);
		var frame = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame == 4)
			{
				if (stagePasses == 0) throw "The Stage skipped the Cairo callbacks.";
				Sys.println("OPENFL_CAIRO_SHARED_BUTTON_READY");
			}
		});
		app.exec();
	}

	#if !harness_capture
	private static function checkSharedAncestorColor():Void
	{
		function state():Shape
		{
			final shape = new Shape();
			shape.graphics.beginFill(0xA05028, 0.5);
			shape.graphics.drawRect(0, 0, 10, 10);
			shape.graphics.endFill();
			return shape;
		}
		final root = new Sprite();
		final shared = state();
		final first = new SimpleButton(shared);
		first.x = first.y = 4;
		root.addChild(first);
		final parent = new Sprite();
		parent.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 8);
		root.addChild(parent);
		final second = new SimpleButton(shared);
		second.x = 28;
		second.y = 4;
		second.transform.colorTransform = new ColorTransform(0.5, 1, 1, 1, 64);
		parent.addChild(second);

		final pixels = new BitmapData(64, 40, false, 0xFF000000);
		pixels.draw(root);
		final sharedColor = pixels.getPixel(31, 7);
		root.removeChild(first);
		final control = new SimpleButton(state());
		control.x = second.x;
		control.y = second.y;
		control.transform.colorTransform = second.transform.colorTransform;
		parent.addChild(control);
		pixels.fillRect(pixels.rect, 0xFF000000);
		pixels.draw(root);
		final controlColor = pixels.getPixel(31, 7);
		pixels.dispose();
		if (controlColor == 0) throw "The independently rendered button states must contain artwork.";
		// Half-alpha compositing can round by one channel step across the two draw paths.
		for (shift in [16, 8, 0])
		{
			final sharedChannel = (sharedColor >>> shift) & 0xFF;
			final controlChannel = (controlColor >>> shift) & 0xFF;
			if (Math.abs(sharedChannel - controlChannel) > 1)
				throw 'Expected shared state color near ${StringTools.hex(controlColor, 6)}, got ${StringTools.hex(sharedColor, 6)}.';
		}
	}
	#end

	private static function checkCalls(calls:Array<String>, expected:String):Void
	{
		final actual = calls.join("|");
		if (actual != expected) throw 'Expected Cairo callbacks $expected, got $actual.';
		calls.resize(0);
	}
}
