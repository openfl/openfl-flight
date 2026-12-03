package openfl.net._internal;

#if (!flash && sys && target.threaded && (!flash_doc_gen || air_doc_gen))
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.BytesOutput;
import openfl.net.dns.AAAARecord;
import openfl.net.dns.ARecord;
import openfl.net.dns.MXRecord;
import openfl.net.dns.PTRRecord;
import openfl.net.dns.ResourceRecord;
import openfl.net.dns.SRVRecord;
import sys.io.File;
import sys.net.Host;
import sys.net.Socket;

private typedef NameServer = {host:String, port:Int};

@:noCompletion
class DnsQuery
{
	private static inline final A = 1;
	private static inline final PTR = 12;
	private static inline final MX = 15;
	private static inline final AAAA = 28;
	private static inline final SRV = 33;

	public static function isSupported():Bool
	{
		return systemNameServers().length > 0;
	}

	public static function resolve(host:String, recordType:Class<ResourceRecord>):Array<ResourceRecord>
	{
		final type = switch (recordType)
		{
			case ARecord: A;
			case AAAARecord: AAAA;
			case MXRecord: MX;
			case PTRRecord: PTR;
			case SRVRecord: SRV;
			default: throw "Unsupported DNS resource record type.";
		};
		if (host == null || host.length == 0) throw "A DNS query name is required.";
		final queryName = type == PTR ? reverseName(host) : normalizeName(host);
		final id = Std.random(65536);
		final packet = makeQuery(id, queryName, type);
		var failure:Dynamic = "No DNS resolver is configured.";
		for (server in systemNameServers())
		{
			var response:Bytes;
			try
			{
				response = exchange(server, packet);
			}
			catch (error:Dynamic)
			{
				failure = error;
				continue;
			}
			return readResponse(response, id, queryName, type);
		}
		throw failure;
	}

	private static dynamic function systemNameServers():Array<NameServer>
	{
		try
		{
			final servers = [];
			final nameserver = ~/^\s*nameserver\s+([0-9.]+)(?:\s|$)/;
			for (line in File.getContent("/etc/resolv.conf").split("\n"))
			{
				if (!nameserver.match(line)) continue;
				final host = nameserver.matched(1);
				if (ipv4Parts(host) != null) servers.push({host: host, port: 53});
			}
			return servers;
		}
		catch (_:Dynamic)
		{
			return [];
		}
	}

	private static function exchange(server:NameServer, packet:Bytes):Bytes
	{
		final socket = new Socket();
		try
		{
			socket.setTimeout(2);
			socket.connect(new Host(server.host), server.port);
			socket.output.bigEndian = true;
			socket.output.writeUInt16(packet.length);
			socket.output.write(packet);
			socket.output.flush();
			socket.input.bigEndian = true;
			final response = socket.input.read(socket.input.readUInt16());
			socket.close();
			return response;
		}
		catch (error:Dynamic)
		{
			socket.close();
			throw error;
		}
	}

	private static function normalizeName(host:String):String
	{
		final name = StringTools.endsWith(host, ".") ? host.substr(0, host.length - 1) : host;
		if (name.length == 0 || name.length > 253) throw "Invalid DNS query name.";
		for (label in name.split("."))
		{
			if (label.length == 0 || label.length > 63 || !~/^[a-zA-Z0-9_-]+$/.match(label))
				throw "Invalid DNS query label.";
		}
		return name.toLowerCase();
	}

	private static function makeQuery(id:Int, name:String, type:Int):Bytes
	{
		final output = new BytesOutput();
		output.bigEndian = true;
		output.writeUInt16(id);
		output.writeUInt16(0x0100);
		output.writeUInt16(1);
		for (_ in 0...3) output.writeUInt16(0);
		for (label in name.split("."))
		{
			output.writeByte(label.length);
			output.writeString(label);
		}
		output.writeByte(0);
		output.writeUInt16(type);
		output.writeUInt16(1);
		return output.getBytes();
	}

	private static function readResponse(packet:Bytes, id:Int, name:String, type:Int):Array<ResourceRecord>
	{
		final input = new BytesInput(packet);
		input.bigEndian = true;
		final responseId = input.readUInt16();
		final flags = input.readUInt16();
		final questions = input.readUInt16();
		final answers = input.readUInt16();
		if (responseId != id || (flags & 0xfa00) != 0x8000 || questions != 1)
			throw "Invalid DNS response header.";
		input.position = 12;
		if (readName(packet, input).toLowerCase() != name || input.readUInt16() != type || input.readUInt16() != 1)
			throw "DNS response did not match the query.";
		final code = flags & 15;
		if (code == 3) throw 'DNS name does not exist: ${name}.';
		if (code != 0) throw 'DNS resolver returned error ${code} for ${name}.';

		final records:Array<ResourceRecord> = [];
		for (_ in 0...answers)
		{
			final owner = readName(packet, input);
			final answerType = input.readUInt16();
			final recordClass = input.readUInt16();
			final ttl = input.readInt32();
			final length = input.readUInt16();
			final end = input.position + length;
			if (end > packet.length) throw "Incomplete DNS resource record.";
			if (answerType == type && recordClass == 1)
			{
				final record = readRecord(type, packet, input, length);
				if (input.position != end) throw "Invalid DNS resource record length.";
				record.name = owner;
				record.ttl = ttl < 0 ? 0 : ttl;
				records.push(record);
			}
			input.position = end;
		}
		return records;
	}

	private static function readRecord(type:Int, packet:Bytes, input:BytesInput, length:Int):ResourceRecord
	{
		return switch (type)
		{
			case A:
				if (length != 4) throw "Invalid A record length.";
				final record = new ARecord();
				record.address = [for (_ in 0...4) input.readByte()].join(".");
				record;
			case AAAA:
				if (length != 16) throw "Invalid AAAA record length.";
				final record = new AAAARecord();
				record.address = formatIpv6([for (_ in 0...8) input.readUInt16()]);
				record;
			case MX:
				final record = new MXRecord();
				record.preference = input.readUInt16();
				record.exchange = readName(packet, input);
				record;
			case PTR:
				final record = new PTRRecord();
				record.ptrdName = readName(packet, input);
				record;
			case SRV:
				final record = new SRVRecord();
				record.priority = input.readUInt16();
				record.weight = input.readUInt16();
				record.port = input.readUInt16();
				record.target = readName(packet, input);
				record;
			default:
				throw "Unsupported DNS answer.";
		};
	}

	private static function readName(packet:Bytes, input:BytesInput):String
	{
		final labels = [];
		var cursor = input.position;
		var resume = -1;
		var length = 0;
		for (_ in 0...256)
		{
			if (cursor >= packet.length) throw "Incomplete DNS name.";
			final size = packet.get(cursor++);
			if (size == 0)
			{
				input.position = resume < 0 ? cursor : resume;
				return labels.join(".");
			}
			if ((size & 0xc0) == 0xc0)
			{
				if (cursor >= packet.length) throw "Incomplete DNS name pointer.";
				if (resume < 0) resume = cursor + 1;
				final target = ((size & 0x3f) << 8) | packet.get(cursor);
				if (target >= cursor - 1) throw "Invalid DNS name pointer.";
				cursor = target;
			}
			else
			{
				length += size + 1;
				if (size > 63 || length > 254 || cursor + size > packet.length) throw "Invalid DNS name label.";
				labels.push(packet.getString(cursor, size));
				cursor += size;
			}
		}
		throw "DNS name has too many compression pointers.";
	}

	private static function ipv4Parts(value:String):Null<Array<Int>>
	{
		final parts = value.split(".");
		if (parts.length != 4) return null;
		final result:Array<Int> = [];
		for (part in parts)
		{
			if (!~/^\d{1,3}$/.match(part)) return null;
			final number = Std.parseInt(part);
			if (number == null || number > 255) return null;
			result.push(number);
		}
		return result;
	}

	private static function reverseName(host:String):String
	{
		final ipv4 = ipv4Parts(host);
		if (ipv4 != null)
		{
			ipv4.reverse();
			return ipv4.join(".") + ".in-addr.arpa";
		}
		final tail = host.lastIndexOf(":");
		if (tail >= 0 && host.indexOf(".") >= 0)
		{
			final mapped = ipv4Parts(host.substr(tail + 1));
			if (mapped == null) throw "A PTR lookup requires an IP address.";
			host = host.substr(0, tail + 1) + StringTools.hex((mapped[0] << 8) | mapped[1]) + ":"
				+ StringTools.hex((mapped[2] << 8) | mapped[3]);
		}
		final groups = host.split("::");
		if (groups.length > 2) throw "A PTR lookup requires an IP address.";
		final left = groups[0] == "" ? [] : groups[0].split(":");
		final right = groups.length == 2 && groups[1] != "" ? groups[1].split(":") : [];
		final present = left.length + right.length;
		if (groups.length == 1 ? present != 8 : present >= 8) throw "A PTR lookup requires an IP address.";
		final parts = left.concat([for (_ in present...8) "0"]).concat(right);
		final hex = new StringBuf();
		for (part in parts)
		{
			if (!~/^[a-fA-F0-9]{1,4}$/.match(part)) throw "A PTR lookup requires an IP address.";
			hex.add(StringTools.lpad(part.toLowerCase(), "0", 4));
		}
		final digits = hex.toString().split("");
		digits.reverse();
		return digits.join(".") + ".ip6.arpa";
	}

	private static function formatIpv6(values:Array<Int>):String
	{
		var bestStart = 0;
		var bestLength = 1;
		var start = 0;
		for (i in 0...9)
		{
			if (i == 8 || values[i] != 0)
			{
				if (i - start > bestLength)
				{
					bestStart = start;
					bestLength = i - start;
				}
				start = i + 1;
			}
		}
		final hex = [for (value in values) StringTools.hex(value).toLowerCase()];
		if (bestLength < 2) return hex.join(":");
		return hex.slice(0, bestStart).join(":") + "::" + hex.slice(bestStart + bestLength).join(":");
	}
}
#end
