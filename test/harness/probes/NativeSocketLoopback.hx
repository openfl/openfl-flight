import openfl.errors.IOError;
import openfl.errors.SecurityError;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.net.Socket;
import sys.net.Host;
import sys.net.Socket as SysSocket;
import sys.thread.Thread;

#if socket_reference
import openfl.Lib;
#elseif openfl_flight_native_host
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
#end

class NativeSocketLoopback
{
	static function main():Void
	{
		#if openfl_flight_native_host
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? FlightDesktopBackend.WINIT : FlightDesktopBackend.SDL;
		final host = new FlightDesktopHost("Native Socket test", 160, 100, true, Sys.args()[0], "socket-test", backend);
		#end
		var done = false;
		final address = new Host("127.0.0.1");
		final server = new SysSocket();
		server.bind(address, 0);
		server.listen(1);
		final serverPort = server.host().port;
		final endpointAddress:Null<String> = #if (eval || hl) null #else address.host #end;
		final refused = new SysSocket();
		refused.bind(address, 0);
		final refusedPort = refused.host().port;

		Thread.create(function()
		{
			final first = server.accept();
			first.output.writeByte(first.input.readByte());
			try first.input.readByte() catch (_:haxe.io.Eof) {}
			first.close();

			final second = server.accept();
			second.output.writeByte(second.input.readByte());
			second.close();
			server.close();
		});

		final socket = new Socket();
		final owner = Thread.current();
		final events:Array<String> = [];
		var secondConnection = false;
		final deadline = haxe.Timer.delay(function() throw new haxe.Exception("Loopback lifecycle timed out."), 5000);
		#if socket_reference
		final frames = new haxe.Timer(10);
		final root = Lib.current;
		frames.run = function() root.dispatchEvent(new Event(Event.ENTER_FRAME));
		#end
		verifyDisconnected(socket);
		try
		{
			socket.close();
			throw new haxe.Exception("Closing an idle socket succeeded.");
		}
		catch (_:IOError) {}
		try
		{
			socket.connect(address.host, 65536);
			throw new haxe.Exception("An invalid port was accepted.");
		}
		catch (_:SecurityError) {}
		socket.addEventListener(Event.CONNECT, function(_)
		{
			events.push("connect");
			if (!(Thread.current() == owner) || !socket.connected || socket.localAddress != endpointAddress || socket.remoteAddress != endpointAddress
				|| socket.localPort <= 0 || socket.remotePort != serverPort)
				throw new haxe.Exception("Invalid connected state or socket endpoints.");
			socket.writeByte(secondConnection ? 0x6e : 0x6d);
			if (socket.bytesPending != 1) throw new haxe.Exception("The byte was not queued.");
			socket.flush();
			if (socket.bytesPending != 0) throw new haxe.Exception("The byte was not flushed.");
		});
		socket.addEventListener(ProgressEvent.SOCKET_DATA, function(event)
		{
			events.push("socketData");
			if (!(Thread.current() == owner) || event.bytesLoaded != 1 || event.bytesTotal != 0 || socket.bytesAvailable != 1
				|| socket.readUnsignedByte() != (secondConnection ? 0x6e : 0x6d) || socket.bytesAvailable != 0)
				throw new haxe.Exception("Unexpected loopback data.");
			if (!secondConnection)
			{
				socket.close();
				verifyDisconnected(socket);
				secondConnection = true;
				socket.connect(address.host, serverPort);
			}
		});
		socket.addEventListener(Event.CLOSE, function(_)
		{
			events.push("close");
			verifyDisconnected(socket);
			socket.timeout = 200;
			socket.connect(address.host, refusedPort);
		});
		socket.addEventListener(IOErrorEvent.IO_ERROR, function(event)
		{
			events.push("ioError");
			verifyDisconnected(socket);
			if (!(Thread.current() == owner) || event.text != "Connection failed" || !event.bubbles
				|| events.join(",") != "connect,socketData,connect,socketData,close,ioError")
				throw new haxe.Exception('Unexpected socket events: ${events.join(",")} (${event.text}).');
			deadline.stop();
			#if socket_reference
			frames.stop();
			#end
			refused.close();
			done = true;
			Sys.println("OPENFL_SOCKET_LOOPBACK_OK");
		});
		socket.connect(address.host, serverPort);
		#if openfl_flight_native_host
		try
		{
			var limit = Sys.time() + 5;
			while (!done && Sys.time() < limit && host.pump(true)) Sys.sleep(0.005);
			if (!done) throw new haxe.Exception("Loopback lifecycle timed out.");
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		#end
	}

	private static function verifyDisconnected(socket:Socket):Void
	{
		if (socket.connected || socket.localAddress != null || socket.remoteAddress != null || socket.localPort != 0 || socket.remotePort != 0)
			throw new haxe.Exception("A disconnected socket has an endpoint.");
	}
}
