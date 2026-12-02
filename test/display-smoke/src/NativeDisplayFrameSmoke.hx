import flight.FlightNode;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;

class NativeDisplayFrameSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length != 1) throw "Supply an empty absolute storage directory.";
		final host = new FlightDesktopHost("OpenFL Flight frame smoke", 160, 100, true, args[0], "openfl-frame-smoke", FlightDesktopBackend.WINIT);
		final root = flight.Scene2D.createSprite();
		final manager = flight.Input.createInputManager();
		final state = flight.Input.createInputState();
		final source:flight.InputIngressSource = cast host.inputSource;
		var connection:flight.InputDisposer = null;
		var failure:Null<haxe.Exception> = null;
		try
		{
			NativeBitmapSceneContent.addBitmap(root, 0, 0, 160, 100, 0x111111);
			NativeBitmapSceneContent.addBitmap(root, 76, 20, 30, 24, 0x29A86F);
			connection = flight.Input.connectInputStateToInputManager(state, manager);
			if (connection == null) throw "Flight could not connect mouse input state.";
			flight.Input.attachPointerInput(cast host.inputIngress, manager, source, null);

			if (!host.pump() || !host.renderScene(root)) throw "Flight did not submit the first frame.";
			Sys.println("OPENFL_FLIGHT_NATIVE_FRAME_READY");

			final deadline = Sys.time() + 10;
			var sawClick = false;
			while (Sys.time() < deadline && host.pump())
			{
				if (!host.renderScene(root)) throw "Flight failed to submit a frame.";
				if (flight.Input.isInputPointerButtonDown(state, 0, 0))
				{
					sawClick = true;
					break;
				}
				Sys.sleep(0.01);
			}
			if (!sawClick) throw "The Flight host did not deliver a mouse button press.";
		}
		catch (error:haxe.Exception)
		{
			failure = error;
		}

		if (connection != null)
		{
			flight.Input.detachPointerInput(manager, source);
			flight.Input.freeInputDisposer(connection);
		}
		flight.Input.freeInputManagerRef(cast manager);
		flight.Input.freeInputStateRef(cast state);
		host.close();
		root.free();
		if (failure != null) throw failure;
		Sys.println("PASS native Winit frame and mouse ingress");
	}
}
