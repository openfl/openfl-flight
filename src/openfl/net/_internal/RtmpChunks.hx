package openfl.net._internal;

import haxe.ds.IntMap;
import openfl.utils.ByteArray;

typedef RtmpMessage =
{
	final type:Int;
	final stream:Int;
	final timestamp:Int;
	final payload:ByteArray;
}

private typedef ChunkHeader =
{
	final timestamp:Int;
	final extended:Bool;
	final delta:Int;
	final length:Int;
	final type:Int;
	final stream:Int;
}

private typedef ChunkState =
{
	final header:ChunkHeader;
	var payload:ByteArray;
}

/** Incremental RTMP chunk framing. The transport owns the input buffer. **/
@:noCompletion
class RtmpChunks
{
	public static inline final DEFAULT_SIZE = 128;
	public static inline final MAX_MESSAGE = 0xffffff;
	private static inline final MAX_PENDING = 32 * 1024 * 1024;

	public var size:Int = DEFAULT_SIZE;
	private final streams = new IntMap<ChunkState>();
	private var pending = 0;

	public function new() {}

	public function read(input:ByteArray, receive:RtmpMessage->Void):Bool
	{
		if (input.bytesAvailable == 0) return false;
		final start = input.position;
		final basic = input.readUnsignedByte();
		final format = basic >> 6;
		var channel = basic & 63;
		if (channel < 2)
		{
			final extra = channel + 1;
			if (input.bytesAvailable < extra) return incomplete(input, start);
			channel = 64 + input.readUnsignedByte();
			if (extra == 2) channel += input.readUnsignedByte() << 8;
		}

		final previous = streams.get(channel);
		final continuing = previous != null && previous.payload != null;
		if (format != 0 && previous == null) throw "RTMP chunk has no preceding header.";
		if (continuing && format != 3) throw "RTMP chunk interrupted a message.";

		final headerBytes = switch (format)
		{
			case 0: 11;
			case 1: 7;
			case 2: 3;
			default: 0;
		};
		if (input.bytesAvailable < headerBytes) return incomplete(input, start);
		final time = format == 3 ? 0 : read24(input);
		final length = format < 2 ? read24(input) : previous.header.length;
		final type = format < 2 ? input.readUnsignedByte() : previous.header.type;
		final stream = format == 0 ? readStreamId(input) : previous.header.stream;
		final extended = format == 3 ? previous.header.extended : time == MAX_MESSAGE;
		if (extended && input.bytesAvailable < 4) return incomplete(input, start);
		final wireTime = extended ? input.readInt() : time;
		final delta = format == 3 ? previous.header.delta : wireTime;
		final timestamp = format == 0 ? wireTime : continuing ? previous.header.timestamp : previous.header.timestamp + delta;
		final offset = continuing ? previous.payload.length : 0;
		final count = Std.int(Math.min(size, length - offset));
		if (input.bytesAvailable < count) return incomplete(input, start);
		if (count > MAX_PENDING - pending) throw "RTMP message buffers exceeded the receive limit.";

		final state:ChunkState = continuing ? previous : {
			header: {timestamp: timestamp, extended: extended, delta: delta, length: length, type: type, stream: stream},
			payload: buffer()
		};
		streams.set(channel, state);
		if (count > 0)
		{
			input.readBytes(state.payload, offset, count);
			pending += count;
		}
		if (state.payload.length == length)
		{
			final payload = state.payload;
			state.payload = null;
			pending -= payload.length;
			receive({type: type, stream: stream, timestamp: timestamp, payload: payload});
		}
		return true;
	}

	public function abort(channel:Int):Void
	{
		final state = streams.get(channel);
		if (state == null || state.payload == null) return;
		pending -= state.payload.length;
		state.payload = null;
	}

	public function clear():Void
	{
		streams.clear();
		pending = 0;
	}

	public static inline function buffer():ByteArray
	{
		final bytes = new ByteArray();
		bytes.endian = BIG_ENDIAN;
		return bytes;
	}

	public static function encode(channel:Int, message:RtmpMessage, size:Int):ByteArray
	{
		final length = message.payload.length;
		if (length > MAX_MESSAGE) throw "RTMP message exceeds the 24-bit length.";
		final output = buffer();
		final extended = message.timestamp < 0 || message.timestamp >= MAX_MESSAGE;
		output.writeByte(channel);
		write24(output, extended ? MAX_MESSAGE : message.timestamp);
		write24(output, length);
		output.writeByte(message.type);
		final stream = message.stream;
		output.writeByte(stream);
		output.writeByte(stream >>> 8);
		output.writeByte(stream >>> 16);
		output.writeByte(stream >>> 24);
		if (extended) output.writeInt(message.timestamp);
		var offset = 0;
		while (offset < length)
		{
			if (offset != 0)
			{
				output.writeByte(0xc0 | channel);
				if (extended) output.writeInt(message.timestamp);
			}
			final count = Std.int(Math.min(size, length - offset));
			output.writeBytes(message.payload, offset, count);
			offset += count;
		}
		return output;
	}

	private static inline function incomplete(input:ByteArray, start:Int):Bool
	{
		input.position = start;
		return false;
	}

	public static inline function read24(input:ByteArray):Int
	{
		return (input.readUnsignedByte() << 16) | (input.readUnsignedByte() << 8) | input.readUnsignedByte();
	}

	private static inline function write24(output:ByteArray, value:Int):Void
	{
		output.writeByte(value >>> 16);
		output.writeByte(value >>> 8);
		output.writeByte(value);
	}

	private static inline function readStreamId(input:ByteArray):Int
	{
		return input.readUnsignedByte() | (input.readUnsignedByte() << 8) | (input.readUnsignedByte() << 16)
			| (input.readUnsignedByte() << 24);
	}
}
