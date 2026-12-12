package openfl.net._internal;

#if (hl || cpp)
import flighthost.NativeWorkerLoop;
import haxe.Timer;
import haxe.ds.IntMap;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.SecurityErrorEvent;
import openfl.net.ObjectEncoding;
import openfl.net.Socket;
import openfl.net._internal.RtmpChunks.RtmpMessage;
import openfl.utils.ByteArray;
import sys.thread.EventLoop;
import sys.thread.EventLoop.EventHandler;

private typedef RtmpAddress =
{
	final host:String;
	final port:Int;
	final app:String;
	final url:String;
}

private typedef PendingCommand = (success:Bool, values:Array<Dynamic>)->Void;

private enum RtmpPhase
{
	Opening;
	Handshake;
	HandshakeReply;
	Connecting;
	Connected;
	Closed;
}

/** One native RTMP session. Socket events and client callbacks run on its owner loop. **/
@:noCompletion
class RtmpClient
{
	private static inline final HANDSHAKE_SIZE = 1536;
	private static inline final OUTPUT_CHUNK_SIZE = 4096;
	private static inline final MAX_QUEUE = 32 * 1024 * 1024;
	private static inline final TIMEOUT = 20.0;

	public var connected(get, never):Bool;

	private final endpoint:RtmpAddress;
	private final socket = new Socket();
	private final chunks = new RtmpChunks();
	private final commands = new IntMap<PendingCommand>();
	private final streams = new IntMap<RtmpStream>();
	private final pendingStreams:Array<RtmpStream> = [];
	private final onStatus:Dynamic->Void;
	private final onClose:Void->Void;
	private final onAsyncError:Dynamic->Void;
	private final loop:EventLoop;
	private final deadline:Float;
	private var timeout:EventHandler;
	private var phase = Opening;
	private var input = RtmpChunks.buffer();
	private var handshake:ByteArray;
	private var connectArguments:Array<Dynamic>;
	private var transaction = 1;
	private var outboundChunkSize = RtmpChunks.DEFAULT_SIZE;
	private var sequence = 0;
	private var unacknowledged:Float = 0;
	private var acknowledgementWindow:Float = 0;

	public static function parse(url:String):RtmpAddress
	{
		final pattern = ~/^rtmp:\/\/(\[[0-9a-f:.]+\]|[^\s\/@:?#\[\]]+)(?::([0-9]+))?\/([^\s#]+)$/i;
		if (!pattern.match(url)) return null;
		var host = pattern.matched(1);
		if (host.charAt(0) == "[") host = host.substr(1, host.length - 2);
		final port = pattern.matched(2) == null ? 1935 : Std.parseInt(pattern.matched(2));
		if (port == null || port < 1 || port > 65535) return null;
		return {host: host, port: port, app: pattern.matched(3), url: url};
	}

	public function new(endpoint:RtmpAddress, arguments:Array<Dynamic>, onStatus:Dynamic->Void, onClose:Void->Void, onAsyncError:Dynamic->Void)
	{
		this.endpoint = endpoint;
		this.connectArguments = arguments;
		this.onStatus = onStatus;
		this.onClose = onClose;
		this.onAsyncError = onAsyncError;
		loop = NativeWorkerLoop.current();
		deadline = Timer.stamp() + TIMEOUT;
	}

	public function start():Void
	{
		socket.addEventListener(Event.CONNECT, _ -> beginHandshake());
		socket.addEventListener(ProgressEvent.SOCKET_DATA, _ -> receive());
		socket.addEventListener(IOErrorEvent.IO_ERROR, event -> fail(event.text));
		socket.addEventListener(SecurityErrorEvent.SECURITY_ERROR, event -> fail(event.text));
		socket.addEventListener(Event.CLOSE, _ -> fail("The RTMP server closed its socket."));
		timeout = loop.repeat(() -> {
			if (Timer.stamp() >= deadline) fail("The RTMP connection timed out.");
		}, 100);
		socket.connect(endpoint.host, endpoint.port);
	}

	public function close():Void
	{
		if (phase == Closed) return;
		phase = Closed;
		stopTimeout();
		try socket.close() catch (_:Dynamic) {}
		for (stream in streams) stream.finished();
		for (stream in pendingStreams) stream.finished();
		streams.clear();
		pendingStreams.resize(0);
		commands.clear();
		chunks.clear();
		input.clear();
		handshake = null;
		connectArguments = null;
	}

	public function openStream(command:String, arguments:Array<Dynamic>, onStatus:Dynamic->Void,
			onData:(String, Array<Dynamic>)->Void, onMedia:RtmpMessage->Void, onEnd:Void->Void):RtmpStream
	{
		if (!connected) throw "RTMP is not connected.";
		final stream = new RtmpStream(this, command == "publish", onStatus, onData, onMedia, onEnd);
		pendingStreams.push(stream);
		final id = ++transaction;
		commands.set(id, (success, values) -> {
			pendingStreams.remove(stream);
			final streamID = success && values.length >= 2 ? positiveInteger(values[1]) : 0;
			if (!success || streamID <= 0 || streams.exists(streamID))
			{
				if (!stream.closed) stream.status(failure(command == "publish" ? "NetStream.Publish.BadName" : "NetStream.Play.Failed",
					"The server did not create an RTMP stream."));
				stream.finished();
				return;
			}
			if (stream.closed)
			{
				sendCommand(0, "deleteStream", 0, [null, streamID]);
				return;
			}
			stream.id = streamID;
			streams.set(streamID, stream);
			sendCommand(streamID, command, 0, [null].concat(arguments));
		});
		sendCommand(0, "createStream", id, [null]);
		return stream;
	}

	public function closeStream(stream:RtmpStream):Void
	{
		if (stream.closed) return;
		final id = stream.id;
		stream.finished();
		if (id != 0 && streams.remove(id) && connected)
			sendCommand(0, "deleteStream", 0, [null, id]);
	}

	public function sendData(stream:RtmpStream, handler:String, arguments:Array<Dynamic>):Void
	{
		final values:Array<Dynamic> = [handler];
		sendMessage(5, 18, stream.id, stream.elapsed(), amf(values.concat(arguments)));
	}

	public function call(command:String, arguments:Array<Dynamic>, complete:PendingCommand):Void
	{
		if (!connected) throw "RTMP is not connected.";
		final id = complete == null ? 0 : ++transaction;
		if (complete != null) commands.set(id, complete);
		sendCommand(0, command, id, [null].concat(arguments));
	}

	private function beginHandshake():Void
	{
		if (phase != Opening) return;
		phase = Handshake;
		handshake = RtmpChunks.buffer();
		handshake.writeByte(3);
		handshake.writeInt(0);
		handshake.writeInt(0);
		for (_ in 8...HANDSHAKE_SIZE) handshake.writeByte(Std.random(256));
		try sendBytes(handshake)
		catch (error:Dynamic) fail(Std.string(error));
	}

	private function receive():Void
	{
		if (phase == Closed) return;
		try
		{
			final count = socket.bytesAvailable;
			if (count == 0) return;
			if (input.bytesAvailable + count > MAX_QUEUE) throw "The RTMP socket receive buffer is full.";
			if (input.bytesAvailable == 0) input.clear();
			socket.readBytes(input, input.length, count);
			sequence += count;
			unacknowledged += count;
			if (phase == Handshake)
			{
				if (input.bytesAvailable < 1 + HANDSHAKE_SIZE) return;
				if (input.readUnsignedByte() != 3) throw "The server did not accept RTMP version 3.";
				final server = RtmpChunks.buffer();
				input.readBytes(server, 0, HANDSHAKE_SIZE);
				phase = HandshakeReply;
				sendBytes(server);
			}
			if (phase == HandshakeReply)
			{
				if (input.bytesAvailable < HANDSHAKE_SIZE) return;
				completeHandshake();
			}
			while (phase != Closed && chunks.read(input, receiveMessage)) {}
			if (phase == Closed) return;
			if (acknowledgementWindow > 0 && unacknowledged >= acknowledgementWindow)
			{
				sendControl(3, [sequence]);
				unacknowledged = 0;
			}
			if (input.position > 65536)
			{
				final next = RtmpChunks.buffer();
				if (input.bytesAvailable > 0) input.readBytes(next, 0, input.bytesAvailable);
				input = next;
			}
		}
		catch (error:Dynamic)
		{
			fail(Std.string(error));
		}
	}

	private function completeHandshake():Void
	{
		final echo = RtmpChunks.buffer();
		input.readBytes(echo, 0, HANDSHAKE_SIZE);
		for (index in 8...HANDSHAKE_SIZE)
			if (echo[index] != handshake[index + 1]) throw "The server returned an invalid RTMP handshake echo.";
		handshake = null;
		phase = Connecting;
		final properties = {
			app: endpoint.app,
			tcUrl: endpoint.url,
			flashVer: "FMLE/3.0 (compatible; OpenFL)",
			fpad: false,
			capabilities: 15.0,
			audioCodecs: #if openfl_flight_desktop_audio_samples 1 #else 0 #end,
			videoCodecs: #if openfl_flight_desktop_video 8 #else 0 #end,
			videoFunction: 1.0,
			objectEncoding: 0.0
		};
		commands.set(1, (success, values) -> {
			final info:Dynamic = values.length > 1 ? values[1] : null;
			if (success && info?.code == "NetConnection.Connect.Success")
			{
				phase = Connected;
				stopTimeout();
				sendControl(1, [OUTPUT_CHUNK_SIZE]);
				outboundChunkSize = OUTPUT_CHUNK_SIZE;
				notify(() -> onStatus(info));
			}
			else
			{
				fail(info?.description ?? "The RTMP server rejected the connection.", info?.code);
			}
		});
		final values:Array<Dynamic> = [properties];
		sendCommand(0, "connect", 1, values.concat(connectArguments));
		connectArguments = null;
	}

	private function receiveMessage(message:RtmpMessage):Void
	{
		final input = message.payload;
		switch (message.type)
		{
			case 1:
				if (input.length != 4) throw "Invalid RTMP Set Chunk Size.";
				final size = input.readInt();
				if (size <= 0 || size > RtmpChunks.MAX_MESSAGE) throw "Invalid RTMP chunk size.";
				chunks.size = size;
			case 2:
				if (input.length != 4) throw "Invalid RTMP Abort Message.";
				chunks.abort(input.readInt());
			case 4:
				if (input.length < 2) throw "Invalid RTMP User Control.";
				final kind = input.readUnsignedShort();
				if (kind == 6)
				{
					if (input.bytesAvailable != 4) throw "Invalid RTMP Ping Request.";
					final reply = RtmpChunks.buffer();
					reply.writeShort(7);
					reply.writeInt(input.readInt());
					sendMessage(2, 4, 0, 0, reply);
				}
			case 5, 6:
				if (input.length != (message.type == 5 ? 4 : 5)) throw "Invalid RTMP acknowledgement window.";
				final window:Float = input.readUnsignedInt();
				if (message.type == 5)
					acknowledgementWindow = window;
				else if (window > 0 && window <= 0x7fffffff)
					sendControl(5, [Std.int(window)]);
			case 17, 20:
				if (message.type == 17 && input.readUnsignedByte() != 0) throw "Unsupported RTMP command encoding.";
				receiveCommand(message.stream, values(input));
			case 15, 18:
				final stream = streams.get(message.stream);
				if (stream == null) return;
				if (message.type == 15 && input.readUnsignedByte() != 0) throw "Unsupported RTMP data encoding.";
				final args = values(input);
				final handler = args.shift();
				final method = handler == "@setDataFrame" ? args.shift() : handler;
				if (Std.isOfType(method, String)) notify(() -> stream.data(method, args));
			case 8, 9:
				final stream = streams.get(message.stream);
				stream?.media(message);
			case 22:
				receiveAggregate(message);
			default:
		}
	}

	private function receiveAggregate(message:RtmpMessage):Void
	{
		final body = message.payload;
		var offset:Null<Int> = null;
		while (body.bytesAvailable > 0)
		{
			if (body.bytesAvailable < 15) throw "Incomplete RTMP aggregate tag.";
			final type = body.readUnsignedByte();
			final length = RtmpChunks.read24(body);
			final time = RtmpChunks.read24(body) | (body.readUnsignedByte() << 24);
			RtmpChunks.read24(body);
			if (length > body.bytesAvailable - 4) throw "Invalid RTMP aggregate tag length.";
			if (offset == null) offset = message.timestamp - time;
			final payload = RtmpChunks.buffer();
			if (length > 0) body.readBytes(payload, 0, length);
			if (body.readInt() != 11 + length) throw "Invalid RTMP aggregate tag boundary.";
			if (type == 8 || type == 9 || type == 18)
				receiveMessage({type: type, stream: message.stream, timestamp: time + offset, payload: payload});
			if (phase == Closed) return;
		}
	}

	private function receiveCommand(streamID:Int, values:Array<Dynamic>):Void
	{
		final command = values.shift();
		switch (command)
		{
			case "_result", "_error":
				if (values.length == 0) return;
				final id = positiveInteger(values.shift());
				final reply = commands.get(id);
				if (reply != null && commands.remove(id)) reply(command == "_result", values);
			case "onStatus":
				if (values.length < 3) return;
				final info = values[2];
				final stream = streams.get(streamID);
				if (stream != null) notify(() -> stream.status(info));
				else if (streamID == 0 && phase == Connecting && info != null && info.level == "error")
					fail(info.description ?? "The RTMP server rejected the connection.", info.code);
			default:
		}
	}

	private function sendCommand(stream:Int, command:String, transaction:Int, arguments:Array<Dynamic>):Void
	{
		final values:Array<Dynamic> = [command, transaction];
		sendMessage(3, 20, stream, 0, amf(values.concat(arguments)));
	}

	private function sendControl(type:Int, values:Array<Int>):Void
	{
		final payload = RtmpChunks.buffer();
		for (value in values) payload.writeInt(value);
		sendMessage(2, type, 0, 0, payload);
	}

	private function sendMessage(channel:Int, type:Int, stream:Int, timestamp:Int, payload:ByteArray):Void
	{
		sendBytes(RtmpChunks.encode(channel, {type: type, stream: stream, timestamp: timestamp, payload: payload}, outboundChunkSize));
	}

	private function sendBytes(bytes:ByteArray):Void
	{
		if (bytes.length > MAX_QUEUE - socket.bytesPending) throw "The RTMP socket send buffer is full.";
		socket.writeBytes(bytes);
		socket.flush();
	}

	private static function amf(values:Array<Dynamic>):ByteArray
	{
		final payload = RtmpChunks.buffer();
		payload.objectEncoding = ObjectEncoding.AMF0;
		for (value in values) payload.writeObject(value);
		return payload;
	}

	private static function values(payload:ByteArray):Array<Dynamic>
	{
		final result = [];
		while (payload.bytesAvailable > 0)
		{
			if (result.length == 256) throw "RTMP AMF command has too many values.";
			if (payload[payload.position] == 0x11)
			{
				payload.position++;
				payload.objectEncoding = ObjectEncoding.AMF3;
			}
			else payload.objectEncoding = ObjectEncoding.AMF0;
			result.push(payload.readObject());
		}
		return result;
	}

	private static function positiveInteger(value:Dynamic):Int
	{
		return Std.isOfType(value, Float) && value >= 1 && value <= 0x7fffffff && value == Math.floor(value) ? Std.int(value) : 0;
	}

	private function fail(message:String, ?code:String):Void
	{
		if (phase == Closed) return;
		final wasConnected = connected;
		close();
		onClose();
		notify(() -> onStatus(failure(code ?? (wasConnected ? "NetConnection.Connect.Closed" : "NetConnection.Connect.Failed"), message)));
	}

	private function stopTimeout():Void
	{
		if (timeout == null) return;
		loop.cancel(timeout);
		timeout = null;
	}

	private function notify(callback:Void->Void):Void
	{
		try callback() catch (error:Dynamic) onAsyncError(error);
	}

	private static function failure(code:String, text:String):Dynamic
	{
		return {code: code, level: "error", description: text};
	}

	private inline function get_connected():Bool return phase == Connected;
}

@:allow(openfl.net._internal.RtmpClient)
@:noCompletion
class RtmpStream
{
	public var id(default, null) = 0;
	public var publishing(default, null) = false;
	public var closed(default, null) = false;

	private final client:RtmpClient;
	private final publisher:Bool;
	private final onStatus:Dynamic->Void;
	private final onData:(String, Array<Dynamic>)->Void;
	private final onMedia:RtmpMessage->Void;
	private final onEnd:Void->Void;
	private var started:Float;

	public function new(client:RtmpClient, publisher:Bool, onStatus:Dynamic->Void, onData:(String, Array<Dynamic>)->Void, onMedia:RtmpMessage->Void, onEnd:Void->Void)
	{
		this.client = client;
		this.publisher = publisher;
		this.onStatus = onStatus;
		this.onData = onData;
		this.onMedia = onMedia;
		this.onEnd = onEnd;
	}

	public function close():Void client.closeStream(this);

	public function send(handler:String, arguments:Array<Dynamic>):Void client.sendData(this, handler, arguments);

	private function status(info:Dynamic):Void
	{
		if (closed || info == null) return;
		if (publisher)
		{
			switch (info.code)
			{
				case "NetStream.Publish.Start":
					publishing = true;
					started = Timer.stamp();
				case "NetStream.Unpublish.Success", "NetStream.Publish.BadName", "NetStream.Publish.Denied":
					publishing = false;
				default:
			}
		}
		onStatus(info);
	}

	private inline function data(handler:String, arguments:Array<Dynamic>):Void onData(handler, arguments);

	private inline function media(message:RtmpMessage):Void onMedia(message);

	private inline function elapsed():Int return Std.int((Timer.stamp() - started) * 1000);

	private function finished():Void
	{
		if (closed) return;
		closed = true;
		publishing = false;
		id = 0;
		onEnd();
	}
}
#end
