import openfl.events.Event;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.net.URLLoader;
import openfl.net.URLLoaderDataFormat;
import openfl.net.URLRequest;
import openfl.net.URLRequestHeader;
import openfl.net.URLRequestMethod;
import openfl.net.URLStream;
import openfl.net.URLVariables;
import openfl.utils.ByteArray;
import sys.thread.Thread;

#if openfl_flight_native_host
import openfl.display._internal.FlightDesktopHost;
#end

class NativeURLLoaderLoopback
{
	static function main():Void
	{
		var args = Sys.args();
		var base = args[0];
		#if !no_ssl
		var certificate = Sys.getEnv("OPENFL_TEST_CERTIFICATE");
		if (certificate != null) sys.ssl.Socket.DEFAULT_CA = sys.ssl.Certificate.loadFile(certificate);
		#end
		#if openfl_flight_native_host
		var host = new FlightDesktopHost("Native HTTP test", 160, 100, true, args[1], "http-test");
		#end
		var done = false;
		var owner = Thread.current();
		var timeout = haxe.Timer.delay(function() throw new haxe.Exception("The HTTP test timed out"), 8000);
		var loader = new URLLoader();
		var status:HTTPStatusEvent = null;
		loader.addEventListener(HTTPStatusEvent.HTTP_RESPONSE_STATUS, function(event) status = event);
		loader.addEventListener(IOErrorEvent.IO_ERROR, function(event) throw new haxe.Exception(event.text));
		loader.addEventListener(Event.COMPLETE, function(_)
		{
			if (Thread.current() != owner) throw new haxe.Exception("HTTP events ran on the worker");
			if (loader.data != "flight ✓" || status.status != 200 || status.responseURL != base + "/text")
				throw new haxe.Exception("Unexpected HTTP response");
			var names = [for (header in status.responseHeaders) header.name.toLowerCase()];
			if (!names.contains("x-openfl")) throw new haxe.Exception("Response header was lost");
			verifyVariables(base, function()
			{
				verifyStream(base, function()
				{
					verifyCancellation(base, function()
					{
						timeout.stop();
						done = true;
						Sys.println("OPENFL_NATIVE_HTTP_OK");
					});
				});
			});
		});
		loader.load(new URLRequest(base + "/redirect"));

		#if openfl_flight_native_host
		try
		{
			var deadline = Sys.time() + 8;
			while (!done && Sys.time() < deadline && host.pump()) Sys.sleep(0.005);
			if (!done) throw new haxe.Exception("The Flight desktop HTTP test timed out");
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		#end
	}

	static function verifyVariables(base:String, next:Void->Void):Void
	{
		var loader = new URLLoader();
		loader.dataFormat = URLLoaderDataFormat.VARIABLES;
		loader.addEventListener(IOErrorEvent.IO_ERROR, function(event) throw new haxe.Exception(event.text));
		loader.addEventListener(Event.COMPLETE, function(_)
		{
			var variables:URLVariables = loader.data;
			if (variables.mark != "✓") throw new haxe.Exception("Incorrect URL variables");
			next();
		});
		var request = new URLRequest(base + "/variables");
		request.data = {query: "with a space"};
		loader.load(request);
	}

	static function verifyStream(base:String, next:Void->Void):Void
	{
		var stream = new URLStream();
		stream.addEventListener(IOErrorEvent.IO_ERROR, function(event) throw new haxe.Exception(event.text));
		stream.addEventListener(Event.COMPLETE, function(_)
		{
			if (stream.bytesAvailable != 1 || stream.readUnsignedByte() != 0xe1) throw new haxe.Exception("Incorrect URLStream binary response");
			next();
		});
		var request = new URLRequest(base + "/echo");
		request.method = URLRequestMethod.POST;
		request.requestHeaders = [new URLRequestHeader("X-OpenFL", "stream")];
		var bytes = new ByteArray();
		bytes.writeByte(0xe1);
		request.data = bytes;
		stream.load(request);
	}

	static function verifyCancellation(base:String, next:Void->Void):Void
	{
		var loader = new URLLoader();
		loader.addEventListener(Event.COMPLETE, function(_) throw new haxe.Exception("A cancelled URLLoader emitted COMPLETE"));
		loader.addEventListener(IOErrorEvent.IO_ERROR, function(event) throw new haxe.Exception(event.text));
		loader.addEventListener(ProgressEvent.PROGRESS, function(event)
		{
			if (event.bytesLoaded != 65536 || event.bytesTotal != 131072) throw new haxe.Exception("Incorrect HTTP progress");
			loader.close();
			var truncated = new URLLoader();
			truncated.addEventListener(IOErrorEvent.IO_ERROR, function(_) next());
			truncated.load(new URLRequest(base + "/truncated"));
		});
		loader.load(new URLRequest(base + "/cancel"));
	}
}
