import openfl.errors.ArgumentError;
import openfl.errors.IllegalOperationError;
import openfl.events.AsyncErrorEvent;
import openfl.events.NetStatusEvent;
import openfl.net.NetConnection;
import openfl.net.NetStream;
import openfl.net.Responder;

class NativeRtmpProbe
{
	static function main():Void
	{
		final args = Sys.args();
		final uri = args[0];
		final tls = StringTools.startsWith(uri, "rtmps:");
		final reject = args[2] == "reject";
		if (args[1] != null && args[1] != "-") sys.ssl.Socket.DEFAULT_CA = sys.ssl.Certificate.loadFile(args[1]);
		final connection = new NetConnection();
		if (tls) connection.proxyType = "best";
		final publisher = new NetStream(connection);
		final subscriber = new NetStream(connection);
		var called = false;
		var dataReceived = false;
		var failureReported = false;
		var closed = false;
		var rejected = false;
		final done = () -> {
			if (!called || !dataReceived || !failureReported) return;
			publisher.close();
			subscriber.close();
			final pending = new NetStream(connection);
			pending.addEventListener(NetStatusEvent.NET_STATUS, _ -> throw "A cancelled stream received status");
			pending.play("cancelled");
			pending.close();
			connection.call("barrier", new Responder(_ -> connection.close()));
		};
		subscriber.client = {
			fail: () -> throw "Subscriber handler failed",
			message: (label:String, count:Int) -> {
				if (label != "é" || count != 42 || dataReceived) throw "Invalid RTMP subscriber callback";
				dataReceived = true;
				done();
			}
		};
		subscriber.addEventListener(AsyncErrorEvent.ASYNC_ERROR, event -> {
			if (event.text != "Subscriber handler failed") throw event.text;
			failureReported = true;
			done();
		});
		subscriber.addEventListener(NetStatusEvent.NET_STATUS, event -> {
			if (event.info.code != "NetStream.Play.Start") throw "Unexpected play status " + event.info.code;
		});
		publisher.addEventListener(NetStatusEvent.NET_STATUS, event -> {
			if (event.info.code != "NetStream.Publish.Start") throw "Unexpected publish status " + event.info.code;
			publisher.send("@setDataFrame", "onMetaData", {title: "Test"});
			publisher.send("message", "é", 42);
			final data = haxe.io.Bytes.alloc(6 * 1024 * 1024);
			data.fill(0, data.length, 120);
			publisher.send("bulk", data.toString());
			subscriber.play("stream");
		});
		connection.addEventListener(AsyncErrorEvent.ASYNC_ERROR, event -> throw event.text);
		connection.addEventListener(NetStatusEvent.NET_STATUS, event -> {
			switch (event.info.code)
			{
				case "NetConnection.Connect.Success":
					if (reject || connection.usingTLS != tls || connection.protocol != (tls ? "rtmps" : "rtmp") || connection.uri != uri)
						throw "Unexpected NetConnection transport state";
					publisher.publish("stream", "live");
					connection.call("sum", new Responder(value -> {
						if (value != 42) throw "Invalid RTMP result";
						called = true;
						done();
					}), 40, 2);
				case "NetConnection.Connect.Closed":
					closed = true;
				case "NetConnection.Connect.Failed" if (reject):
					if (rejected || event.info.level != "error" || !StringTools.startsWith(event.info.description, "RTMPS TLS handshake failed:"))
						throw "Unexpected TLS rejection: " + event.info.description;
					rejected = true;
					Sys.println(event.info.code + " " + event.info.level + ": " + event.info.description);
				default:
					throw event.info.code + ": " + event.info.description;
			}
		});
		try
		{
			publisher.send("message");
			throw "An unpublished stream accepted data";
		}
		catch (_:IllegalOperationError) {}
		connection.connect(uri, "fixture");
		final deadline = Sys.time() + 12;
		while (!closed && !rejected && Sys.time() < deadline)
		{
			sys.thread.Thread.current().events.progress();
			Sys.sleep(0.002);
		}
		try
		{
			final state = connection.usingTLS;
			throw "Unexpected disconnected TLS state: " + state;
		}
		catch (_:ArgumentError) {}
		if (reject)
		{
			if (!rejected || closed || connection.uri != null) throw "Expected a failed TLS connection";
			return;
		}
		if (!closed || !called || !dataReceived || !failureReported) throw "RTMP exchange timed out.";
		Sys.println("PASS RTMP publish, play, metadata, callback and RPC");
	}
}
