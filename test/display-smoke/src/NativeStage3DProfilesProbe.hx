import openfl.Vector;
import openfl.display.Application;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DProfile;
import openfl.errors.ArgumentError;
import openfl.events.ErrorEvent;
import openfl.events.Event;

class NativeStage3DProfilesProbe
{
	static function main():Void
	{
		final app = new Application();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final window = app.createWindow({width: 64, height: 48, storageRoot: Sys.args()[0], flightBackend: backend});
		final layer = window.stage.stage3Ds[0];
		var phase = 0;
		var extended:Context3D = null;
		var finished = false;
		layer.addEventListener(ErrorEvent.ERROR, _ -> {
			switch (phase++)
			{
				case 0:
					if (layer.context3D != null) throw "Unsupported profile published a context.";
					final candidates:Vector<Context3DProfile> = Vector.ofArray([BASELINE_CONSTRAINED, STANDARD_EXTENDED, BASELINE_EXTENDED, BASELINE]);
					layer.requestContext3DMatchingProfiles(candidates);
					candidates[2] = BASELINE;
				case 2:
					if (layer.context3D != extended) throw "An incompatible request replaced a live context.";
					extended.dispose();
				case 6:
					if (layer.context3D != null) throw "A forced software request accepted an automatic host context.";
					finished = true;
					window.close();
				default: throw "Unexpected Stage3D profile error.";
			}
		});
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = layer.context3D;
			switch (phase++)
			{
				case 1:
					if (context.profile != BASELINE_EXTENDED) throw "Matching did not select the highest supported profile.";
					context.createTexture(4096, 1, BGRA, false).dispose();
					if (!rejects(() -> context.createTexture(4097, 1, BGRA, false)) || !rejects(() -> context.createCubeTexture(1025, BGRA, false)))
						throw "Extended texture limits were ignored.";
					extended = context;
					layer.requestContext3D(AUTO, BASELINE);
				case 3:
					if (context == extended || context.profile != BASELINE_EXTENDED) throw "Recreation did not preserve the selected profile.";
					context.dispose(false);
					layer.requestContext3D(AUTO, BASELINE_CONSTRAINED);
				case 4:
					if (context.profile != BASELINE_CONSTRAINED) throw "Constrained profile was not selected.";
					var disallowed = false;
					try context.createRectangleTexture(8, 8, BGRA, false) catch (_:Dynamic) disallowed = true;
					if (!disallowed) throw "Constrained context allowed a rectangular texture.";
					context.dispose(false);
					layer.requestContext3D();
				case 5:
					if (context.profile != BASELINE) throw "The default request did not select baseline.";
					context.createRectangleTexture(2048, 1, BGRA, false).dispose();
					if (!rejects(() -> context.createTexture(2049, 1, BGRA, false)) || !rejects(() -> context.createRectangleTexture(1, 2049, BGRA, false)))
						throw "Baseline texture limits were ignored.";
					context.configureBackBuffer(32, 32, 0, false);
					var disallowed = false;
					try context.configureBackBuffer(context.maxBackBufferWidth + 1, 32, 0, false) catch (_:Dynamic) disallowed = true;
					if (!disallowed || context.backBufferWidth != 32) throw "The device back-buffer limit did not preserve the active buffer.";
					context.dispose(false);
					layer.requestContext3D(SOFTWARE, BASELINE);
				default: throw "Unexpected Stage3D profile creation.";
			}
		});
		if (!rejects(() -> layer.requestContext3DMatchingProfiles(Vector.ofArray([cast 6])))) throw "An invalid profile list was accepted.";
		layer.requestContext3D(AUTO, STANDARD);
		if (layer.context3D != null || app.exec() != 0 || !finished) throw "The asynchronous Stage3D profile probe did not finish.";
		Sys.println("PASS Stage3D profile negotiation, recreation and limits on " + backend);
	}

	static function rejects(action:Void->Void):Bool
	{
		try action() catch (_:ArgumentError) return true;
		return false;
	}
}
