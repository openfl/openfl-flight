import haxe.io.Bytes;
import lime.net.HTTPRequest;
import lime.net.HTTPRequest._HTTPRequestErrorResponse;

class LimeHTTPFailureProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final failure = new _HTTPRequestErrorResponse(422, "failure body");
		if (failure.error != 422 || failure.responseData != "failure body")
			throw "The Lime error response did not retain its error and payload.";
		#if js
		final origin = js.Browser.window.location.origin;
		final request = new HTTPRequest<String>(origin + "/error");
		request.enableResponseHeaders = true;
		request.load().onComplete(_ -> throw "A 422 request completed successfully.").onError(error -> {
			if (error != 422 || request.responseStatus != 422 || request.responseData != "failure body"
				|| request.responseHeaders == null || request.responseHeaders.length == 0)
				throw "A failed HTTP status did not retain its body and response headers.";
			checkTextAbort(origin, true, () -> checkTextAbort(origin, false, () -> checkBinaryAbort(origin)));
		});
		#else
		Sys.println("PASS Lime typed HTTP error response");
		#end
	}

	#if js
	static function checkTextAbort(origin:String, manual:Bool, done:Void->Void):Void
	{
		final request = new HTTPRequest<String>(origin + "/slow");
		request.enableResponseHeaders = true;
		if (!manual) request.timeout = 50;
		request.load().onComplete(_ -> throw "An aborted HTTP request completed successfully.").onError(error -> {
			if (error != 0 || request.responseStatus != 0 || request.responseData != ""
				|| request.responseHeaders == null || request.responseHeaders.length != 0)
				throw "An aborted text request returned unexpected response metadata.";
			done();
		});
		if (manual) haxe.Timer.delay(request.cancel, 50);
	}

	static function checkBinaryAbort(origin:String):Void
	{
		final request = new HTTPRequest<Bytes>(origin + "/slow");
		request.load().onComplete(_ -> throw "An aborted binary request completed successfully.").onError(error -> {
			if (error != 0 || request.responseStatus != 0 || request.responseData != null || request.responseHeaders != null)
				throw "An aborted binary request returned unexpected response metadata.";
			js.Browser.document.body.dataset.flightApp = "pass";
		});
		haxe.Timer.delay(request.cancel, 50);
	}
	#end
}
