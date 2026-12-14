import haxe.io.Bytes;
import openfl.events.DatagramSocketDataEvent;
import openfl.events.Event;
import openfl.net.DatagramSocket;
import openfl.utils.ByteArray;
import sys.thread.Thread;

#if socket_reference
import openfl.Lib;
#elseif openfl_flight_native_host
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
#end

class NativeDatagramSocketLoopback
{
	static function main():Void
	{
		#if openfl_flight_native_host
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? FlightDesktopBackend.WINIT : FlightDesktopBackend.SDL;
		final host = new FlightDesktopHost("Native UDP test", 160, 100, true, Sys.args()[0], "udp-test", backend);
		#elseif socket_reference
		final root = Lib.current;
		final frames = new haxe.Timer(10);
		frames.run = function() root.dispatchEvent(new Event(Event.ENTER_FRAME));
		#end
		final owner = Thread.current();
		final address = "127.0.0.1";
		final receiver = new DatagramSocket();
		final sender = new DatagramSocket();
		if (!DatagramSocket.isSupported || receiver.bound || receiver.connected)
			throw new haxe.Exception("Unexpected unbound datagram state.");
		receiver.bind(0, address);
		sender.bind(0, address);
		if (!receiver.bound || receiver.connected || receiver.localAddress != address || receiver.localPort <= 0
			|| sender.localPort <= 0 || receiver.localPort == sender.localPort)
			throw new haxe.Exception("Datagram sockets did not bind to separate loopback ports.");
		final payload = ByteArray.fromBytes(Bytes.ofHex("006661628000"));
		var complete = false;
		var count = 0;
		var closed = 0;
		final timeout = haxe.Timer.delay(function() throw new haxe.Exception("Datagram loopback timed out."), 5500);
		receiver.addEventListener(Event.CLOSE, function(_)
		{
			if (receiver.bound) throw new haxe.Exception("A closed UDP socket stayed bound.");
			closed++;
		});
		receiver.addEventListener(DatagramSocketDataEvent.DATA, function(event:DatagramSocketDataEvent)
		{
			if (!(Thread.current() == owner) || event.srcAddress != address || event.dstAddress != address
				|| event.srcPort != sender.localPort || event.dstPort != receiver.localPort)
				throw new haxe.Exception("Unexpected UDP event endpoints or callback thread.");
			count++;
			var received = event.data.readUnsignedByte();
			if (count == 1)
			{
				if (received != 0x61 || event.data.readUnsignedByte() != 0x62 || event.data.bytesAvailable != 0)
					throw new haxe.Exception("The addressed UDP packet was not sliced correctly.");
				sender.connect(address, receiver.localPort);
				if (!sender.connected || sender.remotePort != receiver.localPort) throw new haxe.Exception("UDP peer assignment failed.");
				sender.send(payload, 4);
			}
			else
			{
				if (count != 2 || received != 0x80 || event.data.readUnsignedByte() != 0 || event.data.bytesAvailable != 0)
					throw new haxe.Exception("The connected UDP packet was not sliced correctly.");
				receiver.close();
				sender.close();
				if (closed != 1) throw new haxe.Exception("Closing the UDP receiver did not raise Event.CLOSE.");
				timeout.stop();
				#if socket_reference
				frames.stop();
				#end
				complete = true;
				Sys.println("OPENFL_DATAGRAM_LOOPBACK_OK");
			}
		});
		receiver.receive();
		sender.send(payload, 2, 2, address, receiver.localPort);
		#if openfl_flight_native_host
		try
		{
			final limit = Sys.time() + 5;
			while (!complete && Sys.time() < limit && host.pump(true)) Sys.sleep(0.005);
			if (!complete) throw new haxe.Exception("Datagram loopback timed out.");
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		#end
	}
}
