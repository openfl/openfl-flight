import haxe.io.Bytes;
import lime.app.Future;
import lime.net.HTTPRequest;
import lime.net.HTTPRequest._IHTTPRequest;
import lime.net.HTTPRequestHeader;
import lime.net.HTTPRequestMethod;

class LimeHTTPCompatibilityProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final origin = #if js js.Browser.window.location.origin #else Sys.args()[0] #end;
		#if (lime_http_reference && sys)
		final application = new lime.app.Application();
		final window = application.createWindow({width: 32, height: 32, hidden: true});
		#end

		final binary = new HTTPRequest<String>(origin + "/echo");
		final options:_IHTTPRequest = binary;
		options.contentType = null;
		options.method = POST;
		options.data = Bytes.ofHex("00e980ff");

		final form = new HTTPRequest<String>(origin + "/echo");
		form.contentType = null;
		form.method = POST;
		form.formData.set("a", "two words");

		final overrideType = new HTTPRequest<String>(origin + "/echo");
		overrideType.contentType = "application/x-probe";
		overrideType.method = POST;
		overrideType.data = Bytes.ofString("ok");
		overrideType.headers.push(new HTTPRequestHeader("Content-Type", "application/x-unused"));
		#if sys
		overrideType.userAgent = "ignored-agent";
		overrideType.headers.push(new HTTPRequestHeader("User-Agent", "lime-probe"));
		#end

		final query = new HTTPRequest<String>(origin + "/echo");
		query.contentType = null;
		query.data = Bytes.ofString("ignored body");
		query.formData.set("ignored", true);

		final defaultAgent = #if sys "|libcurl-agent/1.0" #else "" #end;
		final overrideAgent = #if sys "|lime-probe" #else "" #end;
		final checks = expect(binary, "application/octet-stream|00e980ff" + defaultAgent)
			.then(_ -> expect(form, "application/x-www-form-urlencoded|613d74776f253230776f726473" + defaultAgent))
			.then(_ -> expect(overrideType, "application/x-probe|6f6b" + overrideAgent))
			.then(_ -> expect(query, "application/octet-stream|" + defaultAgent))
			.then(_ -> new HTTPRequest<HTTPProbeResponse>(origin + "/legacy").load());
		final converted = checks.then(result -> {
			if (result.hex != "e980") throw "The generated response converter did not receive the original bytes.";
			return Future.withValue(result);
		});
		#if js
		final text = converted.then(_ -> expect(new HTTPRequest<String>(origin + "/legacy"), "é€"))
			.then(_ -> expect(new HTTPRequest<String>(origin + "/utf16-bom"), "λ"))
			.then(_ -> expect(new HTTPRequest<String>(origin + "/utf8-bom"), "✓"))
			.then(_ -> expect(new HTTPRequest<String>(origin + "/invalid-charset"), "✓"));
		final result = text.then(_ -> new HTTPRequest<Bytes>(origin + "/legacy").load());
		result.onError(error -> throw error).onComplete(bytes -> {
			if (bytes.toHex() != "e980") throw "The binary response's bytes changed.";
			js.Browser.document.body.dataset.flightApp = "pass";
		});
		#else
		converted.onError(error -> throw error).onComplete(_ -> {
			Sys.println("PASS Lime HTTP request bodies, content types and User-Agent");
			#if lime_http_reference
			window.close();
			#end
		});
		#end
		#if (lime_http_reference && sys)
		if (application.exec() != 0) throw "The reference Lime application failed.";
		#end
	}

	static function expect(request:HTTPRequest<String>, expected:String):Future<String>
	{
		return request.load().then(value -> {
			if (value != expected || request.responseData != value || request.responseStatus != 200)
				throw 'HTTP response for ${request.uri} was $value. Expected $expected.';
			return Future.withValue(value);
		});
	}
}

class HTTPProbeResponse
{
	public final hex:String;

	public function new(hex:String) this.hex = hex;

	public static function fromBytes(bytes:Bytes):HTTPProbeResponse return new HTTPProbeResponse(bytes.toHex());
}
