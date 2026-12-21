import lime.app.Application;
import lime.system.ClipboardFormat;
import lime.ui.DragData;
import lime.ui.DropAction;
import lime.ui.Window;

/**
	Lime 8.4 drag and drop on the desktop host's window system: "Lime Drag Probe" is a drop target that takes copies
	and prints each drag event as "REAL <event>", and pressing the mouse in "Lime Drag Probe Source" drags text out
	of it, printing "REAL out <action>" as the drag ends. Driven by test/display-smoke/check-native-lime-drag.sh.
	Build with `-cp lime/src -D lime_flight -D lime=8.4.0-rc.1 -D lime_cffi`.
**/
class LimeDragProbe
{
	static var heard:Array<String> = [];

	static function describe(data:DragData):String
	{
		final files:Array<String> = data.getData(FILE_LIST);
		return "text=" + data.getData(TEXT) + " files=" + (files == null ? "null" : files.join(",")) + " url=" + data.getData(URL)
			+ " has=" + [for (format in [TEXT, HTML, URL, FILE_LIST]) data.hasFormat(format) ? "1" : "0"].join("");
	}

	static function main():Void
	{
		final app = new Application();
		final target = app.createWindow({title: "Lime Drag Probe", width: 200, height: 150, x: 0, y: 0});
		final source = app.createWindow({title: "Lime Drag Probe Source", width: 60, height: 60, x: 400, y: 0});

		target.dropTarget = true;
		Sys.println("SUPPORTED " + DragData.isSupported + " TARGET " + target.dropTarget);

		var over = false;
		target.onDragEnter.add((data, x, y) -> {
			over = false;
			heard.push("enter allowed=" + (data.allowedActions : Int) + " " + describe(data));
			target.dropAction = COPY;
		});
		target.onDragOver.add((x, y) -> {
			if (!over) heard.push("over");
			over = true;
		});
		target.onDragLeave.add(() -> heard.push("leave"));
		target.onDrop.add((data, x, y) -> heard.push("drop action=" + (target.dropAction : Int) + " " + describe(data)));
		target.onDropStart.add(() -> heard.push("start"));
		target.onDropFile.add(file -> heard.push("file " + file));
		target.onDropText.add(text -> heard.push("text " + text));
		target.onDropEnd.add(() -> heard.push("end"));

		source.onMouseDown.add((x, y, button) -> {
			final data = new DragData();
			data.setData(TEXT, "dragged out café");
			source.doDragDrop(data, null, 0, 0, DropAction.COPY | DropAction.MOVE).onComplete(action -> heard.push("out " + (action : Int)));
		});

		var last = 0;
		app.onUpdate.add(_ -> {
			if (heard.length != last)
			{
				for (i in last...heard.length) Sys.println("REAL " + heard[i]);
				last = heard.length;
			}
		});
		Sys.println("READY Lime Drag Probe");
		app.exec();
	}
}
