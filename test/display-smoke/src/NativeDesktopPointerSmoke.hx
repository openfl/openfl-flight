import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.display._internal.FlightDesktopPointerInput.FlightDesktopPointerAction;
import openfl.display._internal.FlightDesktopScene;

class NativeDesktopPointerSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "sdl" ? FlightDesktopBackend.SDL : FlightDesktopBackend.WINIT;
		final host = new FlightDesktopHost("OpenFL Flight frame smoke", 160, 100, true, args[0], "openfl-pointer-smoke", backend);
		final scene = new FlightDesktopScene(160, 100);
		final root = scene.root;
		final actions:Array<FlightDesktopPointerAction> = [];
		var failure:Null<haxe.Exception> = null;
		try
		{
			NativeBitmapSceneContent.addBitmap(root, 0, 0, 200, 120, 0x111111);
			NativeBitmapSceneContent.addBitmap(root, 76, 20, 30, 24, 0x29A86F);
			if (!host.pump() || !host.renderScene(root)) throw "Flight did not submit the first frame.";
			checkResize(host, scene);
			host.setPointerListener(event -> {
				if (event.x != 85 || event.y != 28) return;
				switch (event.action)
				{
					case MOVE:
						if (actions.length == 0) actions.push(MOVE);
					case DOWN, UP:
						if (event.button == 0) actions.push(event.action);
					case WHEEL:
						if (event.deltaY == 0 || event.wheelPixels) throw "Expected a line scroll from the physical mouse wheel.";
						actions.push(WHEEL);
					default:
				}
			});
			if (!host.pump() || !host.renderScene(root)) throw "Flight did not present the resized scene.";
			Sys.println("OPENFL_FLIGHT_NATIVE_FRAME_READY");
			final deadline = Sys.time() + 10;
			host.run(_ -> actions.indexOf(WHEEL) < 0 && Sys.time() < deadline, () -> 100);
			if (actions.join(",") != [MOVE, DOWN, UP, WHEEL].join(",")) throw 'Unexpected $backend pointer sequence $actions';
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}
		host.close();
		scene.close();
		if (failure != null) throw failure;
		Sys.println('PASS native $backend window resize, motion, press, release, and wheel coordinates');
	}

	static function checkResize(host:FlightDesktopHost, scene:FlightDesktopScene):Void
	{
		var bounds = host.getBounds();
		if (bounds.width != 160 || bounds.height != 100) throw 'Unexpected initial window size $bounds';
		host.resize(200, 120);
		final deadline = Sys.time() + 4;
		while (host.pump() && Sys.time() < deadline)
		{
			bounds = host.getBounds();
			if (bounds.width == 200 && bounds.height == 120)
			{
				scene.resize(bounds.width, bounds.height);
				return;
			}
			Sys.sleep(0.01);
		}
		throw 'The native window did not resize to 200 by 120. Reported bounds $bounds';
	}
}
