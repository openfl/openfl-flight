import openfl.errors.ArgumentError;
import openfl.events.NetStatusEvent;
import openfl.net.NetConnection;

class RtmpsBrowserProbe
{
	static function main():Void
	{
		final connection = new NetConnection();
		final statuses:Array<String> = [];
		connection.addEventListener(NetStatusEvent.NET_STATUS, event -> statuses.push(event.info.code + ":" + event.info.level));
		connection.proxyType = "best";
		connection.connect("rtmps://127.0.0.1:1/live");
		if (statuses.join(",") != "NetConnection.Connect.Failed:error" || connection.uri != null)
			throw "Unexpected Chromium RTMPS result: " + statuses;
		try
		{
			final state = connection.usingTLS;
			throw "Unexpected disconnected TLS state: " + state;
		}
		catch (_:ArgumentError) {}
		trace("PASS Chromium RTMPS status " + statuses[0]);
		js.Browser.document.body.dataset.flightApp = "pass";
	}
}
