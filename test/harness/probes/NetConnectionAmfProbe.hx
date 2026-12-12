import openfl.events.NetStatusEvent;
import openfl.net.NetConnection;
import openfl.net.ObjectEncoding;
import openfl.net.Responder;

class NetConnectionAmfProbe
{
	static function main():Void
	{
		final connection = new NetConnection();
		var closed = false;
		connection.addEventListener(NetStatusEvent.NET_STATUS, event ->
		{
			switch (event.info.code)
			{
				case "NetConnection.Connect.Closed": closed = true;
				case "NetConnection.Connect.Success":
				default: throw event.info.code + ": " + event.info.description;
			}
		});
		final origin = #if js js.Browser.window.location.origin #else Sys.args()[0] #end;
		connection.connect(origin + "/amf");
		connection.objectEncoding = ObjectEncoding.AMF0;
		connection.call("Example.amf0", new Responder(value ->
		{
			if (value != "reply") throw "Wrong AMF0 result";
			connection.objectEncoding = ObjectEncoding.AMF3;
			connection.call("Example.amf3", new Responder(_ -> throw "AMF3 fault reached the result callback", fault ->
			{
				if (fault != "bad") throw "Wrong AMF3 fault";
				connection.close();
				if (!closed) throw "Missing connection close event";
				#if js
				js.Browser.document.body.dataset.amf = "pass";
				#else
				Sys.println("PASS NetConnection HTTP AMF0 result and AMF3 status");
				#end
			}), 7, "é", true, null);
		}, _ -> throw "AMF0 result reached the status callback"), 7, "é", true, null);

		#if sys
		final deadline = Sys.time() + 8;
		while (!closed && Sys.time() < deadline)
		{
			sys.thread.Thread.current().events.progress();
			Sys.sleep(0.01);
		}
		if (!closed) throw "AMF calls timed out";
		#end
	}
}
