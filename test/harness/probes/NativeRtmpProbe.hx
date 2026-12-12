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
		final connection = new NetConnection();
		final publisher = new NetStream(connection);
		final subscriber = new NetStream(connection);
		var called = false;
		var dataReceived = false;
		var failureReported = false;
		var closed = false;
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
					publisher.publish("stream", "live");
					connection.call("sum", new Responder(value -> {
						if (value != 42) throw "Invalid RTMP result";
						called = true;
						done();
					}), 40, 2);
				case "NetConnection.Connect.Closed":
					closed = true;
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
		connection.connect(Sys.args()[0], "fixture");
		final deadline = Sys.time() + 12;
		while (!closed && Sys.time() < deadline)
		{
			sys.thread.Thread.current().events.progress();
			Sys.sleep(0.002);
		}
		if (!closed || !called || !dataReceived || !failureReported) throw "RTMP exchange timed out.";
		Sys.println("PASS RTMP publish, play, metadata, callback and RPC");
	}
}
