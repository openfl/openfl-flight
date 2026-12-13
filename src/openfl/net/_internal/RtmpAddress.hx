package openfl.net._internal;

#if !flash
/** Parsed endpoint shared by the native client and the unsupported-target check. **/
@:noCompletion
class RtmpAddress
{
	public final host:String;
	public final port:Int;
	public final app:String;
	public final url:String;
	public final secure:Bool;

	private function new(host:String, port:Int, app:String, url:String, secure:Bool)
	{
		this.host = host;
		this.port = port;
		this.app = app;
		this.url = url;
		this.secure = secure;
	}

	public static function parse(url:String):RtmpAddress
	{
		final pattern = ~/^(rtmps?):\/\/(\[[0-9a-f:.]+\]|[^\s\/@:?#\[\]]+)(?::([0-9]+))?\/([^\s#]+)$/i;
		if (!pattern.match(url)) return null;
		final secure = pattern.matched(1).toLowerCase() == "rtmps";
		var host = pattern.matched(2);
		if (host.charAt(0) == "[") host = host.substr(1, host.length - 2);
		final port = pattern.matched(3) == null ? (secure ? 443 : 1935) : Std.parseInt(pattern.matched(3));
		if (port == null || port < 1 || port > 65535) return null;
		return new RtmpAddress(host, port, pattern.matched(4), url, secure);
	}
}
#end
