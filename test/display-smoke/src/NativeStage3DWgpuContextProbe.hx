import lime._internal.flight.FlightDesktopPointerInput.FlightDesktopPointerAction;
import lime._internal.flight.FlightDesktopPointerInput.FlightDesktopPointerEvent;
import haxe.io.Bytes;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.display3D.Program3D;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;

class NativeStage3DWgpuContextProbe
{
	private static inline var WIDTH = 64;
	private static inline var HEIGHT = 42;

	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {width: WIDTH, height: HEIGHT, title: "Winit Stage3D context",
			storageRoot: Sys.args()[0], flightBackend: "winit"});
		final stage = window.stage;
		final capture = @:privateAccess window.__desktopHost.captureOperations();
		if (capture == null || window.scale != 1) throw "The Winit Stage3D probe requires one-to-one capturable backing pixels.";
		capture.enable();
		stage.color = 0x203040;

		final overlay = new Sprite();
		overlay.graphics.beginFill(0xF07020);
		overlay.graphics.drawRect(10, 11, 6, 6);
		overlay.graphics.endFill();
		stage.addChild(overlay);
		var hits = 0;
		overlay.addEventListener(MouseEvent.CLICK, event -> {
			if (event.stageX != 12 || event.stageY != 13) throw "Unexpected Stage3D overlay input.";
			hits++;
		});

		final first = stage.stage3Ds[0];
		final second = stage.stage3Ds[1];
		first.x = 4.5;
		first.y = 7.5;
		second.x = 14;
		second.y = 12;
		var requestsReturned = false;
		var phase = 0;
		var firstCreated = 0;
		#if openfl_flight_desktop_stage3d_wgpu_program
		var shader:Program3D = null;
		#end
		first.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		second.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		first.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = first.context3D;
			if (!requestsReturned || context == null || context.maxBackBufferWidth < 20 || context.driverInfo != "WebGPU (Winit)")
				throw "Stage3D must create an asynchronous, device-owned Winit context.";
			firstCreated++;
			if (firstCreated > 1) return;
			#if openfl_flight_desktop_stage3d_wgpu_program
			final assembler = new AGALMiniAssembler();
			final vertices = assembler.assemble("vertex", "mov op, va0");
			shader = context.createProgram();
			shader.upload(vertices, assembler.assemble("fragment", "mov oc, fc0"));
			final firstProgram = @:privateAccess shader.__wgpuProgram;
			shader.upload(vertices, assembler.assemble("fragment", "mov oc, fc1"));
			if (firstProgram == @:privateAccess shader.__wgpuProgram || @:privateAccess firstProgram.handle != null)
				throw "Stage3D did not replace its uploaded Winit shader modules.";
			#end
			context.configureBackBuffer(20, 20, 0, false);
			context.clear(1, 0, 0);
			final bitmap = new BitmapData(6, 6, false, 0x123456);
			context.drawToBitmapData(bitmap, new Rectangle(-1, -1, 4, 4), new Point(1, 1));
			if (bitmap.getPixel(2, 2) != 0xFF0000 || bitmap.getPixel(1, 1) != 0x123456 || bitmap.getPixel(5, 5) != 0x123456)
				throw "Stage3D did not clip the back buffer readback.";
			bitmap.dispose();
			context.present();
		});
		second.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = second.context3D;
			context.configureBackBuffer(10, 10, 0, false);
			context.clear(0, 1, 0);
			context.present();
		});
		@:privateAccess window.__sharedWindow.render.subscribe(_ -> {
			if (first.context3D == null || second.context3D == null) return;
			final pixels = Bytes.alloc(WIDTH * HEIGHT * 4);
			if (!capture.read(0, 0, WIDTH, HEIGHT, pixels)) throw "The Winit stage frame was not readable.";
			switch (phase++)
			{
				case 0:
					check(pixels, 3, 9, "203040");
					check(pixels, 4, 7, "203040");
					check(pixels, 4, 8, "ff0000");
					check(pixels, 18, 13, "00ff00");
					check(pixels, 12, 13, "f07020");
					for (action in [FlightDesktopPointerAction.DOWN, FlightDesktopPointerAction.UP])
					{
						final input:FlightDesktopPointerEvent = {action: action, button: 0, control: false, alt: false, shift: false, command: false,
							x: 12, y: 13, deltaX: 0, deltaY: 0, wheelPixels: false, timeStamp: 100, fromTouch: false, contact: null};
						@:privateAccess window.__onDesktopPointer(input);
					}
					if (hits != 1) throw "Stage3D obscured the 2D input target.";
					stage.removeChild(overlay);
					first.context3D.configureBackBuffer(8, 8, 0, false);
					first.context3D.clear(0, 0, 1);
				case 1:
					check(pixels, 20, 8, "ff0000");
					check(pixels, 12, 13, "ff0000");
					first.context3D.present();
					second.visible = false;
				case 2:
					check(pixels, 5, 9, "0000ff");
					check(pixels, 12, 13, "203040");
					check(pixels, 13, 9, "203040");
					check(pixels, 18, 13, "203040");
					first.context3D.present();
				case 3:
					check(pixels, 5, 9, "000000");
					final previous = first.context3D;
					previous.dispose();
					if (first.context3D != null || !StringTools.endsWith(previous.driverInfo, " (Disposed)"))
						throw "Stage3D did not release its Winit context.";
					#if openfl_flight_desktop_stage3d_wgpu_program
					if (@:privateAccess shader.__wgpuProgram != null) throw "A Winit Stage3D program survived its context.";
					#end
				default:
					if (firstCreated != 2) throw "Stage3D failed to recreate its Winit context.";
					check(pixels, 5, 9, "203040");
					window.close();
			}
		});
		first.requestContext3D();
		second.requestContext3D();
		requestsReturned = true;
		if (app.exec() != 0 || phase != 5) throw "The Winit Stage3D lifecycle was incomplete.";
		Sys.println("PASS public Winit Stage3D creation, clipped readback, swap, 2D composition and input");
	}

	private static function check(pixels:Bytes, x:Int, y:Int, expected:String):Void
	{
		final actual = pixels.sub((y * WIDTH + x) * 4, 3).toHex();
		if (actual != expected) throw 'Unexpected Stage3D pixel at $x,$y: $actual, expected $expected.';
	}
}
