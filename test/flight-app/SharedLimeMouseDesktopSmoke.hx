import lime.ui.MouseButton;
import lime.ui.MouseWheelMode;
import openfl.display.Application;
import openfl.events.MouseEvent;

class SharedLimeMouseDesktopSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({title: "Shared Lime Mouse Smoke", width: 112, height: 80, storageRoot: Sys.args()[0],
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final limeApp = lime.app.Application.current;
		final shared = limeApp.window;
		final actions:Array<String> = [];
		var moved = false;
		var relative = false;
		var openflPressed = false;
		var openflReleased = false;
		var openflWheel = 0;

		window.stage.addEventListener(MouseEvent.MOUSE_DOWN, _ -> openflPressed = true);
		window.stage.addEventListener(MouseEvent.MOUSE_UP, _ -> openflReleased = true);
		window.stage.addEventListener(MouseEvent.MOUSE_WHEEL, _ -> openflWheel++);
		shared.onMouseMove.add((x, y) -> {
			if (x == 41 && y == 32) moved = true;
		});
		shared.onMouseMoveRelative.add((x, y) -> {
			if (x != 0 || y != 0) relative = true;
		});
		shared.onMouseDown.add((x, y, button) -> {
			if (x != 41 || y != 32 || button != MouseButton.LEFT) throw "Native mouse press did not preserve position and button.";
			actions.push("down");
		});
		shared.onMouseUp.add((x, y, button) -> {
			if (x != 41 || y != 32 || button != 0) throw "Native mouse release did not preserve position and button.";
			actions.push("up");
		});
		shared.onMouseWheel.add((x, y, mode) -> {
			if (x != 0 || y <= 0 || mode != MouseWheelMode.UNKNOWN) throw 'Unexpected native wheel values $x, $y, $mode';
			actions.push("wheel");
		});

		final deadline = Sys.time() + 8;
		limeApp.onUpdate.add(_ -> {
			if (actions.length >= 3 || Sys.time() >= deadline) shared.close();
		});
		Sys.println("READY Shared Lime Mouse Smoke");
		app.exec();
		final wheels = actions.slice(2);
		if (!moved || !relative || !openflPressed || !openflReleased || openflWheel == 0 || openflWheel != wheels.length
			|| actions[0] != "down" || actions[1] != "up" || wheels.contains("down") || wheels.contains("up"))
			throw 'Unexpected native Lime and OpenFL mouse events $actions, $moved, $relative, $openflPressed, $openflReleased, $openflWheel';
		Sys.println("PASS native Lime and OpenFL mouse events");
	}
}
