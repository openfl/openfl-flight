import openfl.errors.ArgumentError;
import openfl.events.StatusEvent;
import openfl.net.LocalConnection;

class LocalConnectionProbe
{
	static function main():Void
	{
		if (!LocalConnection.isSupported) throw "Expected a local connection transport.";
		final arguments = Sys.args();
		final name = arguments[1];
		switch (arguments[0])
		{
			case "receive": receive(name);
			case "send": send(name);
			case "contend":
				try new LocalConnection().connect(name) catch (_:ArgumentError)
				{
					Sys.println("DUPLICATE");
					return;
				}
				throw "The connection name gained a second owner.";
			case "reopen":
				final local = new LocalConnection();
				local.connect(name);
				local.close();
				Sys.println("REOPENED");
			default: throw "Expected receive, send, contend or reopen.";
		}
	}

	private static function receive(name:String):Void
	{
		final local = new LocalConnection();
		var expected = 1;
		local.client = {
			deliver: (index:Int, label:String, record:Dynamic) -> {
				if (index != expected++ || label != "é 🎮" || record.value != 42 || record.extra != null)
					throw "LocalConnection changed the call order or AMF arguments.";
				Sys.println('DELIVERED $index');
				if (index == 2) local.close();
			}
		};
		local.connect(name);
		Sys.println("READY");
	}

	private static function send(name:String):Void
	{
		final sender = new LocalConnection();
		var replies = 0;
		sender.addEventListener(StatusEvent.STATUS, event -> {
			replies++;
			if (event.level != (replies <= 2 ? "status" : "error") || event.clone().level != event.level)
				throw 'Unexpected LocalConnection status ${event.level} for reply $replies.';
			Sys.println('STATUS ${event.level}');
			if (replies == 2) sender.send(name, "deliver", 3, "closed", null);
			if (replies > 3) throw "LocalConnection sent duplicate status events.";
		});
		try
		{
			sender.send(name, "close");
			throw "LocalConnection dispatched a reserved method.";
		}
		catch (_:ArgumentError) {}
		try
		{
			sender.send(name, "deliver", StringTools.lpad("", "x", 41 * 1024));
			throw "LocalConnection accepted an oversized message.";
		}
		catch (_:ArgumentError) {}
		for (index in 1...3) sender.send(name, "deliver", index, "é 🎮", {value: 42, extra: null});
	}
}
