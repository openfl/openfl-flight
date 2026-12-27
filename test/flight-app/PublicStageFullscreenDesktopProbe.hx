import openfl.display.Application;
import openfl.display.StageDisplayState;
import openfl.display._internal.FlightDesktopHost;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
import openfl.events.Event;
import openfl.events.FullScreenEvent;
import openfl.geom.Rectangle;

class PublicStageFullscreenDesktopProbe
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {title: "OpenFL fullscreen probe", width: 160, height: 100,
			storageRoot: Sys.args()[0], flightBackend: backend});
		final stage = window.stage;
		final host = FlightDesktopHost.current;
		stage.fullScreenSourceRect = new Rectangle(5, 8, 80, 50);
		final deadline = Sys.time() + 8;
		var transitions = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() >= deadline) throw "The host did not complete the Stage fullscreen transition.";
		});
		stage.addEventListener(FullScreenEvent.FULL_SCREEN, event -> {
			transitions++;
			if (event.bubbles || event.cancelable || !event.interactive
				|| host.isFullscreen() != event.fullScreen || window.fullscreen != event.fullScreen)
				throw "Stage dispatched fullscreen before the native host confirmed it.";
			if (transitions == 1 && event.fullScreen)
			{
				if (stage.displayState != StageDisplayState.FULL_SCREEN_INTERACTIVE || stage.stageWidth != 80 || stage.stageHeight != 50)
					throw "Fullscreen did not apply the Stage source rectangle.";
				stage.fullScreenSourceRect = new Rectangle(5, 8, 90, 60);
				if (stage.stageWidth != 90 || stage.stageHeight != 60) throw "Changing the fullscreen source rectangle did not resize Stage.";
				haxe.Timer.delay(() -> {
					if (!host.windowCommand(FlightDesktopWindowCommand.FULLSCREEN, 0)) throw "The host rejected the fullscreen exit command.";
				}, 80);
			}
			else if (transitions == 2 && !event.fullScreen)
			{
				if (stage.displayState != StageDisplayState.NORMAL || stage.stageWidth != window.width || stage.stageHeight != window.height)
					throw "Host fullscreen exit did not restore Stage's windowed dimensions.";
				window.close();
			}
			else throw "Stage dispatched a repeated fullscreen transition.";
		});
		haxe.Timer.delay(() -> stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE, 100);
		if (app.exec() != 0 || transitions != 2) throw "The public fullscreen probe did not complete.";
		Sys.println('PASS native Stage fullscreen on $backend');
	}
}
