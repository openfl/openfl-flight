import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.display.NativeWindow;
import openfl.display.NativeWindowInitOptions;
import openfl.display.NativeWindowSystemChrome;
import openfl.events.Event;
import openfl.events.MouseEvent;

class NativeSecondaryWindowsProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final main = app.createWindow(cast {
			title: "OpenFL secondary owner",
			width: 144,
			height: 96,
			parameters: {},
			context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final application = NativeApplication.nativeApplication;
		final owner = main.stage.nativeWindow;
		final options = new NativeWindowInitOptions();
		options.owner = owner;
		options.resizable = false;
		options.systemChrome = NativeWindowSystemChrome.NONE;
		final child = new NativeWindow(options);
		final survivor = new NativeWindow(new NativeWindowInitOptions());
		if (child.visible || survivor.visible || child.width != 400 || child.height != 228
			|| child.owner != owner || child.resizable || child.systemChrome != NativeWindowSystemChrome.NONE
			|| owner.listOwnedWindows().length != 1 || owner.listOwnedWindows()[0] != child
			|| application.openedWindows.length != 3)
			throw "Unexpected initial secondary-window state.";
		configure(owner, "OpenFL secondary owner", 20, 20, 0xB82842);
		configure(child, "OpenFL secondary child", 190, 20, 0x2C9849);
		configure(survivor, "OpenFL secondary survivor", 610, 20, 0x245AB5);
		trackPointer(owner, "OWNER_POINTER");
		trackPointer(child, "CHILD_POINTER");
		trackPointer(survivor, "SURVIVOR_POINTER");

		var shown = false;
		var childClicked = false;
		var survivorClicked = false;
		var exiting = false;
		owner.stage.addEventListener(MouseEvent.CLICK, event -> {
			checkClick(event);
			if (!shown)
			{
				shown = true;
				child.visible = true;
				survivor.visible = true;
				Sys.println("SECONDARY_VISIBLE");
			}
			else
			{
				if (!childClicked || !survivorClicked) throw "A secondary window lost its click.";
				owner.close();
			}
		});
		child.stage.addEventListener(MouseEvent.CLICK, event -> {
			checkClick(event);
			if (childClicked || owner.closed) throw "Unexpected child click.";
			childClicked = true;
			Sys.println("CHILD_CLICK");
		});
		survivor.stage.addEventListener(MouseEvent.CLICK, event -> {
			checkClick(event);
			if (!survivorClicked)
			{
				survivorClicked = true;
				Sys.println("SURVIVOR_CLICK");
			}
			else
			{
				if (!owner.closed || !child.closed || application.openedWindows.length != 1)
					throw "The survivor did not outlive the owner and child.";
				survivor.close();
			}
		});
		child.addEventListener(Event.CLOSING, _ -> throw "Closing the owner sent CLOSING to its child.");
		child.addEventListener(Event.CLOSE, _ -> Sys.println("CHILD_CLOSED"));
		owner.addEventListener(Event.CLOSE, _ -> {
			if (!child.closed || survivor.closed || application.openedWindows[0] != survivor)
				throw "Closing the owner did not isolate its child.";
			survivor.stage.color = 0x5220C0;
			Sys.println("OWNER_CLOSED");
		});
		survivor.addEventListener(Event.CLOSE, _ -> Sys.println("SURVIVOR_CLOSED"));
		application.addEventListener(Event.EXITING, _ -> {
			if (!survivor.closed || application.openedWindows.length != 0) throw "The application exited early.";
			exiting = true;
			Sys.println("EXITING");
		});
		Sys.println("READY");
		if (app.exec() != 0 || !exiting) throw "Closing the final window did not exit.";
	}

	private static function configure(window:NativeWindow, title:String, x:Int, y:Int, color:UInt):Void
	{
		window.title = title;
		window.x = x;
		window.y = y;
		window.stage.color = color;
	}

	private static function checkClick(event:MouseEvent):Void
	{
		if (event.stageX != 8 || event.stageY != 8) throw 'Unexpected local click coordinates ${event.stageX},${event.stageY}.';
	}

	private static function trackPointer(window:NativeWindow, marker:String):Void
	{
		window.addEventListener(Event.ACTIVATE, _ -> {
			if (!window.visible) throw "A hidden window reported activation.";
		});
		window.stage.addEventListener(MouseEvent.MOUSE_MOVE, event -> {
			if (event.stageX == 8 && event.stageY == 8) Sys.println(marker);
		});
	}
}
