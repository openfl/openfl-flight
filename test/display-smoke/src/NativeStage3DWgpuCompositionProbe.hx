import haxe.io.Bytes;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass;
import openfl.display3D._internal.Stage3DWgpuBuffers;

class NativeStage3DWgpuCompositionProbe
{
	private static inline var WIDTH = 52;
	private static inline var HEIGHT = 38;

	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {width: WIDTH, height: HEIGHT, title: "Stage3D WGPU composition",
			storageRoot: Sys.args()[0], flightBackend: "winit"});
		final host = @:privateAccess window.__desktopHost;
		final capture = host.captureOperations();
		if (capture == null) throw "Winit presentation capture is required.";
		capture.enable();

		final overlay = new Bitmap(new BitmapData(8, 8, false, 0xD07838));
		overlay.x = 7;
		overlay.y = 10;
		final stage = window.stage;
		stage.addChild(overlay);
		final frame = new FlightDesktopFrame(host);
		final buffers = new Stage3DWgpuBuffers(frame, 17, 19, #if openfl_flight_desktop_stage3d_wgpu_state 4, true #else 0, false #end);
		try
		{
			buffers.clear(48 / 255, 112 / 255, 176 / 255, 1);
			check(buffers.readBack(), 17, 0, 0, "3070b0ff", "offscreen layer");
			#if openfl_flight_desktop_stage3d_wgpu_target
			final crop = buffers.readRegion(14, 16, 3, 3);
			if (crop.length != 36) throw "Stage3D regional readback included padding.";
			check(crop, 3, 2, 2, "3070b0ff", "cropped last pixel");
			#end
			if (buffers.front != null) throw "The drawing target was visible before present.";
			buffers.present();
			buffers.clear(32 / 255, 128 / 255, 56 / 255, 1);
			final root = @:privateAccess stage.__flightNode;
			function render():Bytes
			{
				var usedPass:FlightDesktopRenderPass = null;
				if (!frame.render(host.renderTarget, root, null, 0xFF132435, stage, pass -> {
					usedPass = pass;
					return buffers.front.composite(pass, -3, 7, 26, 16);
				}))
					throw "The combined WGPU pass failed.";
				if (buffers.front.composite(usedPass, -3, 7, 26, 16)) throw "The composition pass escaped its frame callback.";
				final pixels = Bytes.alloc(WIDTH * HEIGHT * 4);
				if (!capture.read(0, 0, WIDTH, HEIGHT, pixels)) throw "The combined WGPU frame was not readable.";
				return pixels;
			}
			final pixels = render();
			check(pixels, WIDTH, 0, 6, "132435ff", "above the layer");
			check(pixels, WIDTH, 0, 8, "3070b0ff", "clipped layer");
			check(pixels, WIDTH, 10, 14, "d07838ff", "2D overlay above Stage3D");
			check(pixels, WIDTH, 22, 22, "3070b0ff", "last layer pixel");
			check(pixels, WIDTH, 23, 22, "132435ff", "right edge of the layer");
			buffers.present();
			check(render(), WIDTH, 0, 8, "208038ff", "second presented layer");
			stage.removeChild(overlay);
			for (_ in 0...2) check(render(), WIDTH, 10, 14, "208038ff", "Stage3D under an empty display list");
			stage.addChild(overlay);
			check(render(), WIDTH, 10, 14, "d07838ff", "2D overlay restored after an empty display list");
			buffers.present();
			check(buffers.front.readPixels(), 17, 0, 0, "00000000", "present without color clear");
		}
		catch (error:haxe.Exception)
		{
			buffers.close();
			frame.close();
			throw error;
		}
		buffers.close();
		frame.close();
		window.close();
		Sys.println("PASS WGPU Stage3D layer clipping, readback and composition behind 2D");
	}

	private static function check(pixels:Bytes, width:Int, x:Int, y:Int, expected:String, label:String):Void
	{
		final actual = pixels.sub((y * width + x) * 4, 4).toHex();
		if (actual != expected) throw 'Unexpected $label pixel at $x,$y: $actual, expected $expected.';
	}
}
