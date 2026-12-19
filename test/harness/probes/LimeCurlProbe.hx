import haxe.io.Bytes;
import lime.net.curl.CURL;
import lime.net.curl.CURLCode;
import lime.net.curl.CURLInfo;
import lime.net.curl.CURLMulti;
import lime.net.curl.CURLMultiCode;
import lime.net.curl.CURLMultiOption;
import lime.net.curl.CURLOption;
import lime.net.curl.CURLVersion;

class LimeCurlProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if (lime_cffi && lime_curl && (hl || cpp))
		final origin = Sys.args()[0];
		if (origin == null || !StringTools.startsWith(origin, "http://127.0.0.1:")) throw "Expected a loopback HTTP fixture.";
		require(CURL.globalInit(CURL.GLOBAL_DEFAULT) == CURLCode.OK, "global init");
		require(StringTools.startsWith(CURL.version(), "libcurl/"), "libcurl version");
		// Lime 8.4 gives curl_version_info's age, features and version number (8.3.2 gave null)
		require(CURL.strerror(CURLCode.OK) != null, "error info");
		final info:Dynamic = CURL.versionInfo(CURLVersion.FIRST);
		final numbers = ~/^libcurl\/([0-9]+)\.([0-9]+)\.([0-9]+)/;
		require(info != null && numbers.match(CURL.version()), "version info");
		require(info.versionNum == (Std.parseInt(numbers.matched(1)) << 16 | Std.parseInt(numbers.matched(2)) << 8 | Std.parseInt(numbers.matched(3))),
			"version info number");
		require(info.age >= 0 && Std.isOfType(info.features, Int), "version info age and features");
		require(CURL.getDate("Sat, 01 Jan 2000 00:00:00 GMT", 0) == 946684800, "date parsing");

		final curl = new CURL();
		require(curl.escape("A B/~", 0) == "A%20B%2F~", "URL escape");
		require(curl.unescape("A%20B%2F~", 0, 0) == "A B/~", "URL unescape");
		final copy = curl.clone();
		require(copy != null && copy != curl, "easy clone identity");
		copy.cleanup();
		final headers:Array<String> = [];
		var body:Bytes = null;
		var progress = 0;
		configure(curl, origin + "/bytes");
		require(curl.setOption(CURLOption.HEADERFUNCTION, (sender:CURL, line:String) -> {
			require(sender == curl, "header callback owner");
			headers.push(line.toLowerCase());
		}) == CURLCode.OK, "header callback registration");
		require(curl.setOption(CURLOption.WRITEFUNCTION, (sender:CURL, bytes:Bytes) -> {
			require(sender == curl, "write callback owner");
			body = bytes.sub(0, bytes.length);
			return bytes.length;
		}) == CURLCode.OK, "write callback registration");
		require(curl.setOption(CURLOption.XFERINFOFUNCTION, (sender:CURL, total:Int, loaded:Int, uploadTotal:Int, uploaded:Int) -> {
			require(sender == curl, "transfer callback owner");
			progress = loaded;
			return 0;
		}) == CURLCode.OK, "transfer callback registration");
		require(curl.perform() == CURLCode.OK, "easy transfer");
		require(body != null && body.toHex() == "4100ff42", "binary payload");
		require(headers.contains("x-lime-probe: ok\r\n") && headers.contains("\r\n"), "individual header lines");
		require(progress == 4, "transfer totals");
		require(curl.getInfo(CURLInfo.RESPONSE_CODE) == 200 && curl.getInfo(CURLInfo.SIZE_DOWNLOAD) == 4, "numeric transfer info");
		curl.cleanup();

		final multi = new CURLMulti();
		final first = new CURL();
		final second = new CURL();
		final payloads:Array<String> = [];
		for (easy in [first, second])
		{
			configure(easy, origin + (easy == first ? "/first" : "/second"));
			require(easy.setOption(CURLOption.WRITEFUNCTION, (_:CURL, bytes:Bytes) -> {
				payloads.push(bytes.toString());
				return bytes.length;
			}) == CURLCode.OK, "multi write callback");
			require(multi.addHandle(easy) == CURLMultiCode.OK, "multi add");
		}
		require(multi.setOption(CURLMultiOption.MAX_TOTAL_CONNECTIONS, 2) == CURLMultiCode.OK, "multi option");
		final deadline = haxe.Timer.stamp() + 5;
		do
		{
			require(multi.perform() == CURLMultiCode.OK, "multi perform");
			if (multi.runningHandles > 0) require(multi.wait(30) == CURLMultiCode.OK, "multi wait");
		}
		while (multi.runningHandles > 0 && haxe.Timer.stamp() < deadline);
		require(multi.runningHandles == 0 && payloads.contains("first") && payloads.contains("second"), "multi payloads");
		final completed = [];
		var message = multi.infoRead();
		while (message != null)
		{
			require(message.result == CURLCode.OK, "multi completion code");
			completed.push(message.curl);
			message = multi.infoRead();
		}
		require(completed.length == 2 && completed.contains(first) && completed.contains(second), "multi completion identity");
		for (easy in [first, second])
		{
			require(multi.removeHandle(easy) == CURLMultiCode.OK, "multi remove");
			easy.cleanup();
		}
		#if lime_flight
		checkFlightClone(origin);
		#end
		CURL.globalCleanup();
		#else
		final disabled = new CURL();
		final multi = new CURLMulti();
		require(disabled.clone() == null && disabled.escape("a b", 0) == null && CURL.version() == null, "disabled easy values");
		require(disabled.perform() == CURLCode.OK && disabled.setOption(CURLOption.URL, "unused") == CURLCode.OK, "disabled easy status");
		require(multi.addHandle(disabled) == CURLMultiCode.OK && multi.runningHandles == 0 && multi.infoRead() == null, "disabled multi");
		#end
		trace("PASS Lime cURL easy and multi API");
	}

	#if (lime_cffi && lime_curl && (hl || cpp))
	static function configure(curl:CURL, url:String):Void
	{
		require(curl.setOption(CURLOption.URL, url) == CURLCode.OK, "URL option");
		require(curl.setOption(CURLOption.NOPROXY, "*") == CURLCode.OK, "loopback proxy bypass");
		require(curl.setOption(CURLOption.TIMEOUT_MS, 1500) == CURLCode.OK, "request timeout");
		require(curl.setOption(CURLOption.HTTPHEADER, ["X-Lime-Probe: ok"]) == CURLCode.OK, "request headers");
	}

	#if lime_flight
	static function checkFlightClone(origin:String):Void
	{
		final source = new CURL();
		configure(source, origin + "/echo");
		var response:String = null;
		require(source.setOption(CURLOption.POSTFIELDS, Bytes.ofHex("c300255a")) == CURLCode.OK, "binary POST option");
		require(source.setOption(CURLOption.WRITEFUNCTION, (owner:CURL, bytes:Bytes) -> {
			require(owner == source, "cloned callback owner");
			response = bytes.toHex();
			return bytes.length;
		}) == CURLCode.OK, "cloned write option");
		final clone = source.clone();
		source.cleanup();
		require(clone != null && clone.perform() == CURLCode.OK && response == "c300255a", "independent cloned POST and headers");
		clone.reset();
		require(clone.perform() != CURLCode.OK, "reset clears URL");
		clone.cleanup();
	}
	#end
	#end

	static function require(condition:Bool, label:String):Void
	{
		if (!condition) throw 'Lime cURL probe failed at $label';
	}
}
