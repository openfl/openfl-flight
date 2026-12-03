import js.Browser;
import openfl.events.DataEvent;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.XMLSocket;

class WebXMLSocketProbe
{
	static function main():Void
	{
		#if socket_reference
		var root = openfl.Lib.current;
		#end
		final location = Browser.window.location;
		final port = Std.parseInt(location.port);
		final received:Array<String> = [];
		final client = new XMLSocket();
		client.addEventListener(Event.CONNECT, function(_)
		{
			if (!client.connected) throw new haxe.Exception("Missing XMLSocket connected state.");
			client.send("<out>✓</out>");
		});
		client.addEventListener(DataEvent.DATA, function(event) received.push(event.data));
		client.addEventListener(IOErrorEvent.IO_ERROR, function(_) throw new haxe.Exception("Unexpected loopback error."));
		client.addEventListener(Event.CLOSE, function(_)
		{
			if (client.connected) throw new haxe.Exception("The XMLSocket still reports connected after close.");
			final failed = new XMLSocket();
			final errors:Array<String> = [];
			failed.addEventListener(Event.CONNECT, function(_) throw new haxe.Exception("The server accepted the error route."));
			failed.addEventListener(Event.CLOSE, function(_)
			{
				errors.push("close");
				js.Syntax.code("globalThis.xmlSocketResult({0})", {received: received, errors: errors});
			});
			failed.addEventListener(IOErrorEvent.IO_ERROR, function(event)
			{
				errors.push(event.type + ":" + failed.connected);
			});
			failed.connect(location.hostname + "/failure", port);
		});
		client.connect(location.hostname + "/xml", port);
	}
}
