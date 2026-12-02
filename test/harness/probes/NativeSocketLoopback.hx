import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.net.Socket;
import sys.net.Host;
import sys.net.Socket as SysSocket;
import sys.thread.Thread;

class NativeSocketLoopback
{
	static function main():Void
	{
		final address = new Host("127.0.0.1");
		final server = new SysSocket();
		server.bind(address, 0);
		server.listen(1);

		Thread.create(function()
		{
			final peer = server.accept();
			peer.output.writeByte(peer.input.readByte());
			try peer.input.readByte() catch (_:haxe.io.Eof) {}
			peer.close();
			server.close();
		});

		final socket = new Socket();
		final deadline = haxe.Timer.delay(function() throw new haxe.Exception("Loopback exchange timed out."), 5000);
		socket.addEventListener(Event.CONNECT, function(_)
		{
			socket.writeByte(0x6d);
			socket.flush();
		});
		socket.addEventListener(IOErrorEvent.IO_ERROR, function(event) throw new haxe.Exception(event.text));
		socket.addEventListener(ProgressEvent.SOCKET_DATA, function(_)
		{
			if (socket.readUnsignedByte() != 0x6d) throw new haxe.Exception("Unexpected loopback value.");
			socket.close();
			deadline.stop();
			Sys.println("OPENFL_SOCKET_LOOPBACK_OK");
		});
		socket.connect("127.0.0.1", server.host().port);
	}
}
