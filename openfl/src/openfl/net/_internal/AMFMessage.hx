package openfl.net._internal;

#if !flash
import openfl.net.ObjectEncoding;
import openfl.utils.ByteArray;
import openfl.utils.Endian;

typedef AMFReply = {
	final success:Bool;
	final value:Dynamic;
}

/** Writes and reads the AMF envelope used by HTTP remoting. **/
@:noCompletion
class AMFMessage
{
	private static inline var AVM_PLUS = 0x11;

	public static function request(command:String, responseURI:String, args:Array<Dynamic>, encoding:ObjectEncoding):ByteArray
	{
		final body = new ByteArray();
		body.objectEncoding = encoding;
		if (encoding == ObjectEncoding.AMF3) body.writeByte(AVM_PLUS);
		body.writeObject(args);

		final packet = new ByteArray();
		packet.endian = Endian.BIG_ENDIAN;
		packet.writeShort(encoding);
		packet.writeShort(0);
		packet.writeShort(1);
		packet.writeUTF(command);
		packet.writeUTF(responseURI);
		packet.writeInt(body.length);
		packet.writeBytes(body);
		packet.position = 0;
		return packet;
	}

	public static function reply(packet:ByteArray, responseURI:String):Null<AMFReply>
	{
		packet.position = 0;
		packet.endian = Endian.BIG_ENDIAN;
		final version = packet.readUnsignedShort();
		if (version != 0 && version != 3) throw "Unsupported AMF packet version";

		final headers = packet.readUnsignedShort();
		for (index in 0...headers)
		{
			final name = packet.readUTF();
			final required = packet.readBoolean();
			if (required) throw 'Unsupported required AMF header "$name"';
			final size = packet.readInt();
			if (size == -1) readValue(packet, size);
			else packet.position = checkedEnd(packet, size);
		}

		var reply:Null<AMFReply> = null;
		final messages = packet.readUnsignedShort();
		for (index in 0...messages)
		{
			final target = packet.readUTF();
			packet.readUTF();
			final value = readValue(packet, packet.readInt());
			if (reply == null && (target == responseURI + "/onResult" || target == responseURI + "/onStatus"))
				reply = {success: target == responseURI + "/onResult", value: value};
		}
		return reply;
	}

	private static function readValue(packet:ByteArray, size:Int):Dynamic
	{
		final end = size == -1 ? -1 : checkedEnd(packet, size);
		if (packet.readUnsignedByte() == AVM_PLUS) packet.objectEncoding = ObjectEncoding.AMF3;
		else
		{
			packet.position--;
			packet.objectEncoding = ObjectEncoding.AMF0;
		}
		final value = packet.readObject();
		if (end != -1 && packet.position != end) throw "AMF message length does not match its body";
		return value;
	}

	private static function checkedEnd(packet:ByteArray, size:Int):Int
	{
		if (size <= 0 || size > packet.bytesAvailable) throw "Invalid AMF message length";
		return packet.position + size;
	}
}
#end
