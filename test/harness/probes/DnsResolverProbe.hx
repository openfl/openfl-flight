import openfl.errors.IllegalOperationError;
import openfl.events.DNSResolverEvent;
import openfl.events.ErrorEvent;
import openfl.net._internal.DnsQuery;
import openfl.net.dns.AAAARecord;
import openfl.net.dns.ARecord;
import openfl.net.dns.DNSResolver;
import openfl.net.dns.MXRecord;
import openfl.net.dns.PTRRecord;
import openfl.net.dns.SRVRecord;
import sys.thread.Thread;

@:access(openfl.net._internal.DnsQuery)
class DnsResolverProbe
{
	static function main():Void
	{
		final port = Std.parseInt(Sys.args()[0]);
		DnsQuery.systemNameServers = () -> [{host: "127.0.0.1", port: port}];
		if (!DNSResolver.isSupported) throw "A configured DNS resolver was reported as unavailable.";
		final resolver = new DNSResolver();
		final caller = Thread.current();
		final expected = [
			"V4.records.test." => "192.0.2.42",
			"v6.records.test" => "2001:db8::42",
			"records.test" => "10 mail.records.test",
			"192.0.2.42" => "v4.records.test",
			"2001:db8::42" => "v6.records.test",
			"_sip._tcp.records.test" => "5 2 5060 sip.records.test",
		];
		var errors = 0;
		var submitted = false;
		function checkFinished():Void
		{
			if (expected.keys().hasNext() || errors != 2) return;
			DnsQuery.systemNameServers = () -> [];
			if (DNSResolver.isSupported) throw "DNS was reported as available without a name server.";
			try
			{
				new DNSResolver();
				throw "DNS was opened without a name server.";
			}
			catch (_:IllegalOperationError) {}
			Sys.println("PASS DNS record types, reverse lookup, and asynchronous errors");
			Sys.exit(0);
		}
		resolver.addEventListener(DNSResolverEvent.LOOKUP, (event:DNSResolverEvent) -> {
			final callerThread = Thread.current() == caller;
			if (!submitted || !callerThread || event.resourceRecords.length != 1)
				throw 'Invalid DNS delivery for ${event.host}. Submitted: ${submitted}, caller thread: ${callerThread}.';
			final record = event.resourceRecords[0];
			final actual = switch (Type.getClass(record))
			{
				case ARecord: (cast record : ARecord).address;
				case AAAARecord: (cast record : AAAARecord).address;
				case PTRRecord: (cast record : PTRRecord).ptrdName;
				case MXRecord:
					final mail:MXRecord = cast record;
					'${mail.preference} ${mail.exchange}';
				case SRVRecord:
					final service:SRVRecord = cast record;
					'${service.priority} ${service.weight} ${service.port} ${service.target}';
				default: throw "Unexpected DNS record class.";
			};
			if (expected.get(event.host) != actual || record.ttl != 180 || record.name == "")
				throw 'Unexpected DNS answer for ${event.host}: ${actual}';
			expected.remove(event.host);
			checkFinished();
		});
		resolver.addEventListener(ErrorEvent.ERROR, (event:ErrorEvent) -> {
			final callerThread = Thread.current() == caller;
			if (!submitted || !callerThread || event.text == null || event.text == "")
				throw 'Invalid DNS error delivery. Submitted: ${submitted}, caller thread: ${callerThread}, error: ${event.text}.';
			if (!StringTools.startsWith(event.text, "DNS name does not exist") && event.text != "Invalid DNS query label.")
				throw "Unexpected DNS error: " + event.text;
			errors++;
			checkFinished();
		});
		resolver.lookup("V4.records.test.", ARecord);
		resolver.lookup("v6.records.test", AAAARecord);
		resolver.lookup("records.test", MXRecord);
		resolver.lookup("192.0.2.42", PTRRecord);
		resolver.lookup("2001:db8::42", PTRRecord);
		resolver.lookup("_sip._tcp.records.test", SRVRecord);
		resolver.lookup("missing.records.test", ARecord);
		resolver.lookup("bad..records.test", ARecord);
		submitted = true;
		haxe.Timer.delay(() -> { throw 'Missing DNS results ${[for (host in expected.keys()) host]} and errors: ${errors} of 2.'; }, 6000);
	}
}
