import lime.app.Application;
import lime.ui.Window;

/**
	Lime 8.4 drop events on the desktop host: first the drops ui.InputEventTest hands the application (PASS or FAIL
	lines), then each real drop part as "REAL <window> <part>", for test/display-smoke/check-native-lime-drop.sh.
	Build with `-cp lime/src -D lime_flight -D lime=8.4.0-rc.1 -D lime_cffi`.
**/
class LimeDropProbe
{
	static var heard:Array<String> = [];

	static function listen(window:Window, name:String):Void
	{
		window.onDropStart.add(() -> heard.push(name + " start"));
		window.onDropFile.add(file -> heard.push(name + " file " + file));
		window.onDropText.add(text -> heard.push(name + " text " + text));
		window.onDropEnd.add(() -> heard.push(name + " end"));
	}

	static function dropEvent(type:Int, text:String, windowID:Int):Void
	{
		var backend = @:privateAccess Application.current.__backend;
		var info = @:privateAccess backend.dropEventInfo;
		info.type = cast type;
		if (text == null) text = "";
		info.file = #if hl @:privateAccess text.toUtf8() #else text #end;
		info.windowID = windowID;
		@:privateAccess backend.handleDropEvent();
	}

	static function check(label:String, expected:String):Void
	{
		final got = heard.join("|");
		Sys.println((got == expected ? "PASS " : "FAIL ") + label + (got == expected ? "" : " got [" + got + "] expected [" + expected + "]"));
		heard = [];
	}

	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({title: "Lime Drop Probe", width: 200, height: 150});
		final other = app.createWindow({title: "Lime Drop Probe Other", width: 60, height: 60, x: 400, y: 0});
		listen(window, "window");
		listen(other, "other");

		dropEvent(0, "C:\\Dropped files\\caf\u00E9 \u6F22.txt", other.id);
		check("file by window", "other file C:\\Dropped files\\caf\u00E9 \u6F22.txt");
		dropEvent(2, null, window.id);
		dropEvent(0, "one.txt", window.id);
		dropEvent(0, "two.txt", window.id);
		dropEvent(3, null, window.id);
		check("files grouped", "window start|window file one.txt|window file two.txt|window end");
		final text = "Dropped caf\u00E9 \u6F22\non two lines";
		dropEvent(2, null, window.id);
		dropEvent(1, text, window.id);
		dropEvent(3, null, window.id);
		check("text", "window start|window text " + text + "|window end");
		dropEvent(2, null, 0);
		dropEvent(1, "text", 0);
		dropEvent(3, null, 0);
		final own = name -> [for (line in heard) if (StringTools.startsWith(line, name + " ")) line].join("|");
		final ok = own("window") == "window start|window text text|window end" && own("other") == "other start|other text text|other end";
		Sys.println((ok ? "PASS" : "FAIL [" + heard.join("|") + "]") + " no window");
		heard = [];

		var last = 0;
		app.onUpdate.add(_ -> {
			if (heard.length != last)
			{
				for (i in last...heard.length) Sys.println("REAL " + heard[i]);
				last = heard.length;
			}
		});
		Sys.println("READY Lime Drop Probe");
		app.exec();
	}
}
