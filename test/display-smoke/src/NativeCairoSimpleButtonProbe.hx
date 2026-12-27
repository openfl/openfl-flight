import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.geom.Matrix;

class NativeCairoSimpleButtonProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final calls:Array<String> = [];
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			final button = populate(root, calls);
			final initial = "54650cef3cb578d8f90c27acc10ee0007cdff62334377a9d1284fc66934f8352";
			final expected = [
				initial, initial,
				"ecd7c1d6c3da6d66587eb986b1c424d94accf0e5ea1b2ca5948421991314aa9b",
				"6851ea997180ca07cb68b4a51bb768ac3c6af271d64628811f99f4aa733fca01",
				"c87e963c9cc0689a121631b9272631885d669acacc25f2247ec5e4014fd7646c"
			];
			for (frame in 1...6)
			{
				update(frame, button, calls);
				final image = new BitmapData(64, 48, true, 0xFF14283C);
				image.draw(root, new Matrix(1, 0, 0, 1, 1, 2));
				checkCalls(frame, calls, frame == 5 ? "replacement|button|empty" : "up|button|empty");
				final pixels = new BytesBuffer();
				for (y in 0...image.height)
					for (x in 0...image.width)
						pixels.addInt32(image.getPixel32(x, y));
				final actual = Sha256.make(pixels.getBytes()).toHex();
				image.dispose();
				if (actual != expected[frame - 1]) throw 'Unexpected Cairo button bitmap in frame $frame. SHA-256 $actual.';
			}
			final state = new Shape();
			paint(state, 0x803A20);
			final image = new BitmapData(16, 16, true, 0);
			image.draw(new SimpleButton(state));
			if (image.getPixel32(5, 5) != 0xFF803A20) throw "A button without render listeners did not draw into BitmapData.";
			image.dispose();
			Sys.println("PASS Cairo SimpleButton BitmapData callbacks and pixels");
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo button",
			width: 64,
			height: 48,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = 0x14283C;
		final button = populate(stage, calls);
		var frame = 0;
		#if openfl_flight_desktop_bitmap_version
		final expected = ["", "up|button|empty", "", "up|button|empty", "up|button|empty", "replacement|button|empty", ""];
		#end
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			#if openfl_flight_desktop_bitmap_version
			if (frame <= expected.length) checkCalls(frame - 1, calls, expected[frame - 1]);
			#else
			calls.resize(0);
			#end
			update(frame, button, calls);
			if (frame == 7) Sys.println("OPENFL_CAIRO_BUTTON_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, calls:Array<String>):SimpleButton
	{
		final up = new Shape();
		up.x = 2;
		up.y = 3;
		paint(up, 0x803A20);
		final over = new Shape();
		paint(over, 0x237F40);
		final down = new Shape();
		paint(down, 0x4848B0);
		final hit = new Shape();
		paint(hit, 0xFFFFFF);
		for (shape in [over, down, hit])
			shape.addEventListener(RenderEvent.RENDER_CAIRO, _ -> throw "An inactive button state was drawn.");
		final button = new SimpleButton(up, over, down, hit);
		button.x = 11;
		button.y = 12;
		root.addChild(button);
		final mask = new Shape();
		mask.graphics.beginFill(0);
		mask.graphics.drawRect(14, 14, 17, 17);
		mask.graphics.endFill();
		root.addChild(mask);
		button.mask = mask;
		trackState(up, button, "up", calls);
		button.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			if (event.objectMatrix.tx != button.x || event.objectMatrix.ty != button.y) throw "Unexpected button callback matrix.";
			calls.push("button");
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(event.objectMatrix);
			renderer.cairo.setSourceRGB(0.2, 0.6, 0.8);
			renderer.cairo.rectangle(0, 16, 22, 3);
			renderer.cairo.fill();
		});
		final empty = new SimpleButton();
		empty.addEventListener(RenderEvent.RENDER_CAIRO, _ -> calls.push("empty"));
		root.addChild(empty);
		return button;
	}

	private static function update(frame:Int, button:SimpleButton, calls:Array<String>):Void
	{
		switch (frame)
		{
			case 3:
				paint(cast button.upState, 0x327098);
			case 4:
				button.upState.x += 3;
			case 5:
				final replacement = new Shape();
				replacement.x = 9;
				replacement.y = 6;
				paint(replacement, 0xAC8028);
				trackState(replacement, button, "replacement", calls);
				button.upState = replacement;
			default:
		}
	}

	private static function trackState(shape:Shape, button:SimpleButton, name:String, calls:Array<String>):Void
	{
		shape.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			if (matrix.tx != button.x + shape.x || matrix.ty != button.y + shape.y) throw "Unexpected state callback matrix.";
			calls.push(name);
			final renderer:CairoRenderer = cast event.renderer;
			renderer.applyMatrix(matrix);
			renderer.cairo.setSourceRGB(0.8, 0.2, 0.4);
			renderer.cairo.rectangle(4, 4, 3, 3);
			renderer.cairo.fill();
		});
	}

	private static function paint(shape:Shape, color:Int):Void
	{
		shape.graphics.clear();
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, 14, 12);
		shape.graphics.endFill();
	}

	private static function checkCalls(frame:Int, calls:Array<String>, expected:String):Void
	{
		final actual = calls.join("|");
		if (actual != expected) throw 'Unexpected Cairo button callbacks in frame $frame. Expected "$expected", got "$actual".';
		calls.resize(0);
	}
}
