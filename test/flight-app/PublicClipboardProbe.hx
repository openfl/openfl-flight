import openfl.desktop.Clipboard;
import openfl.desktop.ClipboardFormats;
import openfl.display.Application;

#if sys
import openfl.text._internal.FlightDesktopText;
#else
import js.Browser;
import js.html.ClipboardEvent;
#end

class PublicClipboardProbe
{
	static final formats = [ClipboardFormats.HTML_FORMAT, ClipboardFormats.RICH_TEXT_FORMAT, ClipboardFormats.TEXT_FORMAT];

	static function check(clipboard:Clipboard, expected:String):Void
	{
		if (clipboard.supportsFilePromise) throw "Clipboard unexpectedly supports file promises.";
		final available = clipboard.formats;
		if (available.length != (expected == null ? 0 : formats.length)) throw "Unexpected clipboard format count.";
		for (index in 0...formats.length)
		{
			final format = formats[index];
			if (clipboard.getData(format) != expected || clipboard.hasFormat(format) != (expected != null)
				|| (expected != null && available[index] != format))
				throw 'Unexpected clipboard value for $format.';
		}
	}

	static function main():Void
	{
		final app = new Application();
		#if sys
		final storage = Sys.args()[1];
		final window = app.createWindow({title: "OpenFL clipboard probe", width: 160, height: 100, storageRoot: storage,
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		var completed = false;
		final deadline = Sys.time() + 12;
		final timer = new haxe.Timer(50);
		if (Sys.args()[0] == "peer")
		{
			if (!FlightDesktopText.writeClipboard("external clipboard Ω")) throw "The external owner could not write the system clipboard.";
			Sys.println("OPENFL_CLIPBOARD_READY");
			var readAdapterWrite = false;
			timer.run = () -> {
				if (Sys.time() >= deadline) throw "The external owner did not observe an OpenFL clipboard change.";
				final current = FlightDesktopText.readClipboard();
				if (!readAdapterWrite && current == "<b>adapter clipboard</b>")
				{
					if (!FlightDesktopText.writeClipboard("external replacement あ")) throw "The external owner could not replace the system clipboard.";
					readAdapterWrite = true;
				}
				else if (readAdapterWrite && current == "")
				{
					completed = true;
					timer.stop();
					window.close();
				}
			};
		}
		else
		{
			final clipboard = Clipboard.generalClipboard;
			check(clipboard, "external clipboard Ω");
			if (!clipboard.setData(ClipboardFormats.HTML_FORMAT, "<b>adapter clipboard</b>")) throw "Clipboard rejected HTML format.";
			timer.run = () -> {
				if (Sys.time() >= deadline) throw "Clipboard did not observe the external replacement.";
				if (clipboard.getData(ClipboardFormats.TEXT_FORMAT) != "external replacement あ") return;
				check(clipboard, "external replacement あ");
				clipboard.clearData(ClipboardFormats.RICH_TEXT_FORMAT);
				check(clipboard, null);
				completed = true;
				timer.stop();
				haxe.Timer.delay(window.close, 200);
			};
		}
		if (app.exec() != 0 || !completed) throw "The clipboard probe did not complete.";
		Sys.println('PASS system clipboard ${Sys.args()[0]}');
		#else
		final window = app.createWindow({width: 160, height: 100});
		final clipboard = Clipboard.generalClipboard;
		Browser.window.document.addEventListener("paste", function(_:ClipboardEvent):Void {
			check(clipboard, "external replacement あ");
			clipboard.clearData(ClipboardFormats.RICH_TEXT_FORMAT);
			check(clipboard, null);
			Browser.document.body.dataset.clipboard = "pass";
			window.close();
		});
		final button = Browser.document.createButtonElement();
		button.id = "clipboard-write";
		button.textContent = "Write clipboard";
		button.onclick = _ -> {
			if (!clipboard.setData(ClipboardFormats.HTML_FORMAT, "<b>adapter clipboard</b>")) throw "Clipboard rejected HTML format.";
			check(clipboard, "<b>adapter clipboard</b>");
		};
		Browser.document.body.appendChild(button);
		Browser.document.body.dataset.clipboard = "ready";
		#end
	}
}
