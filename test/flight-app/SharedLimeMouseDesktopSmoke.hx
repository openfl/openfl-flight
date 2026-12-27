import lime.ui.MouseButton;
import lime.ui.MouseWheelMode;
import openfl.display.Application;
import openfl.events.MouseEvent;

class SharedLimeMouseDesktopSmoke
{
	static function main():Void
	{
		// openfl's Application is the Lime application and its Window the Lime window, as in stock OpenFL
		final app = new LimeMouseApplication();
		final limeApp = app;
		final window = app.createWindow(cast {title: "Shared Lime Mouse Smoke", width: 112, height: 80, storageRoot: Sys.args()[0],
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final shared:lime.ui.Window = window;
		if (lime.app.Application.current != limeApp || limeApp.created != shared)
			throw "The Lime application did not observe the primary window on creation.";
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
		shared.onClose.add(() -> shared.onClose.cancel(), true, 1000);
		shared.close();
		if (limeApp.closed != null || limeApp.window != shared)
			throw "The application observed a canceled primary window close.";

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
		if (limeApp.actions.join(",") != actions.join(",") || !limeApp.moved || !limeApp.relative || limeApp.closed != shared)
			throw "Lime application overrides did not receive the primary window events.";
		Sys.println("PASS native Lime and OpenFL mouse events");
	}
}

private class LimeMouseApplication extends Application
{
	public final actions:Array<String> = [];
	public var created(default, null):lime.ui.Window;
	public var closed(default, null):lime.ui.Window;
	public var moved(default, null) = false;
	public var relative(default, null) = false;

	public override function onMouseDown(x:Float, y:Float, button:MouseButton):Void
	{
		if (x == 41 && y == 32 && button == LEFT) actions.push("down");
	}

	public override function onMouseMove(x:Float, y:Float):Void
	{
		if (x == 41 && y == 32) moved = true;
	}

	public override function onMouseMoveRelative(x:Float, y:Float):Void
	{
		if (x != 0 || y != 0) relative = true;
	}

	public override function onMouseUp(x:Float, y:Float, button:MouseButton):Void
	{
		if (x == 41 && y == 32 && button == LEFT) actions.push("up");
	}

	public override function onMouseWheel(deltaX:Float, deltaY:Float, deltaMode:MouseWheelMode):Void
	{
		if (deltaX == 0 && deltaY > 0 && deltaMode == UNKNOWN) actions.push("wheel");
	}

	public override function onWindowCreate():Void created = window;

	public override function onWindowClose():Void closed = window;
}
