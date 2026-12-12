import js.Browser;
import js.html.IFrameElement;
import js.html.URLSearchParams;
import openfl.events.AsyncErrorEvent;
import openfl.events.StatusEvent;
import openfl.net.LocalConnection;

class LocalConnectionBrowserProbe
{
	static function main():Void
	{
		if (!LocalConnection.isSupported) throw "Expected BroadcastChannel and Web Locks.";
		final name = new URLSearchParams(Browser.location.search).get("receive");
		if (name == null) runSender() else runReceiver(name);
	}

	private static function runReceiver(name:String):Void
	{
		final receiver = new LocalConnection();
		var calls = 0;
		receiver.client = {
			deliver: (sequence:Int, value:String, record:Dynamic) -> {
				if (sequence != ++calls || value != "é 🎮" || record.number != 42 || record.empty != null)
					throw "The browser transport changed AMF data or call order.";
				if (sequence == 2) receiver.close();
			}
		};
		receiver.connect(name);
		Browser.window.parent.postMessage(name, Browser.location.origin);
	}

	private static function runSender():Void
	{
		final name = "openfl-browser-" + Std.string(Math.random());
		final frame:IFrameElement = cast Browser.document.createElement("iframe");
		frame.hidden = true;
		frame.src = '?receive=$name';
		final sender = new LocalConnection();
		var replies = 0;
		sender.addEventListener(StatusEvent.STATUS, event -> {
			if (event.level != (++replies <= 2 ? "status" : "error")) throw "Unexpected LocalConnection status.";
			switch (replies)
			{
				case 1:
					final duplicate = new LocalConnection();
					duplicate.addEventListener(AsyncErrorEvent.ASYNC_ERROR, _ -> sender.send(name, "deliver", 2, "é 🎮", {number: 42, empty: null}));
					duplicate.connect(name);
				case 2: sender.send(name, "deliver", 3, "closed", null);
				case 3:
					frame.remove();
					Browser.document.documentElement.setAttribute("data-local-connection", "pass");
				default: throw "Duplicate LocalConnection status.";
			}
		});
		Browser.window.addEventListener("message", (value:js.html.MessageEvent) -> {
			if (value.source == frame.contentWindow && value.origin == Browser.location.origin && value.data == name)
				sender.send(name, "deliver", 1, "é 🎮", {number: 42, empty: null});
		});
		Browser.document.body.appendChild(frame);
	}
}
