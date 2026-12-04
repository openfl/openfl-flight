import lime.net.HTTPRequest;
import lime.utils.Bytes;

class LimeHTTPRequestProbe
{
	static function main():Void
	{
		#if js
		final origin:String = js.Syntax.code("globalThis.limeProbeOrigin");
		#else
		final origin = Sys.args()[0];
		#end
		#if lime_http_reference
		final application = new lime.app.Application();
		final window = application.createWindow({width: 32, height: 32, hidden: true});
		#end
		final request = new HTTPRequest<String>(origin + "/echo");
		request.method = POST;
		request.enableResponseHeaders = true;
		request.formData.set("value", "lime ✓");
		request.load().onError(error -> throw error).onComplete(text -> {
			if (text != "value=lime%20%E2%9C%93" || request.responseStatus != 201 || request.responseData != text
				|| !Lambda.exists(request.responseHeaders, header -> header.name.toLowerCase() == "x-pair" && header.value == "flight"))
				throw "Form response, headers, or status changed.";
			final binary = new HTTPRequest<Bytes>(origin + "/redirect");
			binary.load().onError(error -> throw error).onComplete(bytes -> {
				if (bytes.toHex() != "00e1ff" || binary.responseStatus != 200 || binary.responseData != bytes)
					throw "Binary redirect did not deliver response bytes.";
				#if js
				js.Syntax.code("globalThis.limeProbePass = true");
				#else
				Sys.println("PASS Lime HTTPRequest");
				#if lime_http_reference
				window.close();
				#end
				#end
			});
		});
		#if lime_http_reference
		if (application.exec() != 0) throw "The reference Lime app failed.";
		#end
	}
}
