package lime.net;

import haxe.io.Bytes;
import lime.app.Future;
import lime.app.Promise;

#if (js && flight_esm)
import flight.esm.HostWeb;
import flight.esm.Net;
import flight.esm.signals.Contract as Signals;
import flight.esm.types.net.Types.NetProgress;
import js.html.AbortController;
import js.html.TextDecoder;
#elseif (hl || cpp)
import flighthost.NativeURLRequest;
#end

#if !macro
@:genericBuild(lime._internal.macros.HTTPRequestMacro.build())
#end
class HTTPRequest<T> extends AbstractHTTPRequest<T> {}

private class AbstractHTTPRequest<T> implements _IHTTPRequest
{
	public var contentType:String;
	public var data:Bytes;
	public var enableResponseHeaders:Bool;
	public var followRedirects:Bool;
	public var formData:Map<String, Dynamic>;
	public var headers:Array<HTTPRequestHeader>;
	public var method:HTTPRequestMethod;
	public var responseData:T;
	public var responseHeaders:Array<HTTPRequestHeader>;
	public var responseStatus:Int;
	public var timeout:Int;
	public var uri:String;
	public var userAgent:String;
	public var withCredentials:Bool;
	public var manageCookies:Bool;

	private var abort:Void->Void;

	public function new(uri:String = null)
	{
		this.uri = uri;
		contentType = "application/x-www-form-urlencoded";
		enableResponseHeaders = false;
		followRedirects = true;
		formData = new Map();
		headers = [];
		method = GET;
		timeout = #if lime_default_timeout Std.parseInt(haxe.macro.Compiler.getDefine("lime-default-timeout")) #else 30000 #end;
		withCredentials = false;
		manageCookies = true;
	}

	public function cancel():Void
	{
		final cancelRequest = abort;
		abort = null;
		if (cancelRequest != null) cancelRequest();
	}

	public function load(uri:String = null):Future<T>
	{
		cancel();
		if (uri != null) this.uri = uri;
		responseData = null;
		responseHeaders = null;
		responseStatus = 0;
		final promise = new Promise<T>();
		if (this.uri == null)
		{
			promise.error("The URI must not be null");
			return promise.future;
		}
		final request = prepare(this.uri);

		#if (js && flight_esm)
		final controller = new AbortController();
		function failRequest():Void
		{
			if (enableResponseHeaders) responseHeaders = [];
			settle(promise, null, false, 0);
		}
		function cancelRequest():Void
		{
			controller.abort();
			failRequest();
		}
		abort = cancelRequest;
		final progress = Signals.createSignal();
		final progressPhase = method == POST ? "upload" : "download";
		Signals.connectSignal(progress, (value:NetProgress) -> {
			if (abort == cancelRequest && value.phase == progressPhase) promise.progress(Std.int(value.loaded), Std.int(value.total));
		});
		Net.sendNetRequest(HostWeb.webHostNet, {
			url: request.url,
			method: method,
			headers: request.headers,
			body: request.body == null ? null : request.body.getData(),
			timeoutMs: timeout > 0 ? timeout : null,
			responseType: "arraybuffer",
			credentials: withCredentials ? "include" : "same-origin",
			redirect: "follow"
		}, {signal: controller.signal, progress: progress}).then(response -> {
			if (abort == cancelRequest)
			{
				abort = null;
				final status = Std.int(response.status);
				responseStatus = status;
				if (enableResponseHeaders)
					responseHeaders = [for (name in Reflect.fields(response.headers)) new HTTPRequestHeader(name, Reflect.field(response.headers, name))];
				final bytes = response.body == null ? null : Bytes.ofData(cast response.body);
				settle(promise, bytes, status >= 200 && status < 400, status, Reflect.field(response.headers, "content-type"));
			}
			return null;
		}, _ -> {
			if (abort == cancelRequest)
			{
				abort = null;
				failRequest();
			}
			return null;
		});
		#elseif (hl || cpp)
		final transport = new NativeURLRequest();
		function cancelRequest():Void transport.cancel();
		abort = cancelRequest;
		// A POST reports its upload, as Lime's does on every target; other requests report their download
		final uploading = method == POST && request.body != null;
		var reportedLoaded = 0;
		var reportedTotal = 0;
		function report(loaded:Int, total:Int):Void
		{
			if (abort != cancelRequest) return;
			reportedLoaded = loaded;
			reportedTotal = total;
			promise.progress(loaded, total);
		}
		transport.start({
			url: request.url,
			method: method,
			headers: request.headers,
			body: request.body,
			timeoutMs: timeout,
			redirect: followRedirects ? "follow" : "manual",
			manageCookies: manageCookies,
			uploadProgress: uploading ? report : null,
			// As curl, which Lime's native requests are made with: credentials go to the initial origin again
			credentialsToInitialOrigin: true
		}, uploading ? (_, _) -> {} : report, response -> {
			if (abort != cancelRequest) return;
			#if (lime >= "8.4.0-rc.1")
			// A body of no stated length, as a chunked one, ends with a report of its whole length
			final length = response.body == null ? 0 : (response.body : Bytes).length;
			if (!uploading && length > 0 && (reportedLoaded != length || reportedTotal != length))
			{
				report(length, length);
				if (abort != cancelRequest) return;
			}
			#end
			abort = null;
			responseStatus = response.status;
			if (enableResponseHeaders)
				responseHeaders = [for (header in response.headers) new HTTPRequestHeader(header.name, header.value)];
			final bytes:Bytes = response.body;
			#if (lime >= "8.4.0-rc.1")
			settle(promise, bytes, response.ok, response.status > 0 ? 'Status ${response.status}' : response.statusText);
			#else
			// Stock Lime reads the error from its empty staging bytes before collecting the HTTP body.
			settle(promise, bytes, response.ok, response.status > 0 ? "" : response.statusText);
			#end
		});
		#else
		final transport = new haxe.Http(request.url);
		for (name in Reflect.fields(request.headers)) transport.setHeader(name, Reflect.field(request.headers, name));
		if (request.body != null) transport.setPostBytes(request.body);
		transport.onStatus = status -> responseStatus = status;
		transport.onBytes = bytes -> settle(promise, bytes, true, null);
		transport.onError = promise.error;
		transport.request(method != GET);
		#end
		return promise.future;
	}

	private function fromBytes(bytes:Bytes):T return cast bytes;

	private function decodeResponse(bytes:Bytes, contentType:String):T return fromBytes(bytes);

	#if (js && flight_esm)
	private function emptyResponse():T return null;
	#end

	private function settle(promise:Promise<T>, bytes:Bytes, success:Bool, error:Dynamic, ?contentType:String):Void
	{
		try
		{
			responseData = bytes == null ? #if (js && flight_esm) emptyResponse() #else null #end : decodeResponse(bytes, contentType);
		}
		catch (conversionError:Dynamic)
		{
			promise.error(conversionError);
			return;
		}
		if (success) promise.complete(responseData) else promise.error(error);
	}

	private function prepare(url:String):{url:String, body:Bytes, headers:Dynamic}
	{
		var body = data;
		if (body == null)
		{
			final entries = [for (name => value in formData) StringTools.urlEncode(name) + "=" + StringTools.urlEncode(Std.string(value))];
			if (entries.length > 0)
			{
				final form = entries.join("&");
				if (method == GET)
				{
					final fragment = url.indexOf("#");
					final suffix = fragment < 0 ? "" : url.substr(fragment);
					if (fragment >= 0) url = url.substr(0, fragment);
					url += (url.indexOf("?") < 0 ? "?" : "&") + form + suffix;
				}
				else body = Bytes.ofString(form);
			}
		}
		final fields:Dynamic = #if js js.lib.Object.create(null) #else {} #end;
		var mimeType = contentType;
		#if sys
		var hasUserAgent = false;
		#end
		for (header in headers)
		{
			final name = header.name.toLowerCase();
			if (name == "content-type")
			{
				if (contentType == null) mimeType = header.value;
			}
			else
			{
				#if sys
				if (name == "user-agent") hasUserAgent = true;
				#end
				// RFC 9110 section 5.3: repeated fields are sent as one, their values joined with commas
				final previous:String = Reflect.field(fields, header.name);
				Reflect.setField(fields, header.name, previous == null ? header.value : previous + ", " + header.value);
			}
		}
		if (mimeType == null && body != null)
			mimeType = data == null ? "application/x-www-form-urlencoded" : "application/octet-stream";
		if (mimeType != null) Reflect.setField(fields, "Content-Type", mimeType);
		#if (hl || cpp)
		if (!hasUserAgent) Reflect.setField(fields, "User-Agent", userAgent == null ? "libcurl-agent/1.0" : userAgent);
		#elseif sys
		if (!hasUserAgent && userAgent != null) Reflect.setField(fields, "User-Agent", userAgent);
		#end
		if (method == GET || method == HEAD) body = null;
		#if (lime >= "8.4.0-rc.1" && (hl || cpp))
		// A POST or PUT without content still says its length is 0 (RFC 9110 section 8.6), as curl sends it
		else if (body == null && (method == POST || method == PUT)) body = Bytes.alloc(0);
		#end
		return {url: url, body: body, headers: fields};
	}
}

@:noCompletion class _HTTPRequestErrorResponse<T>
{
	public var error:Dynamic;
	public var responseData:T;

	public function new(error:Dynamic, responseData:T)
	{
		this.error = error;
		this.responseData = responseData;
	}
}

@:noCompletion interface _IHTTPRequest
{
	public var contentType:String;
	public var data:haxe.io.Bytes;
	public var enableResponseHeaders:Bool;
	public var followRedirects:Bool;
	public var formData:Map<String, Dynamic>;
	public var headers:Array<HTTPRequestHeader>;
	public var method:HTTPRequestMethod;
	public var responseHeaders:Array<HTTPRequestHeader>;
	public var responseStatus:Int;
	public var timeout:Int;
	public var uri:String;
	public var userAgent:String;
	public var withCredentials:Bool;
	public var manageCookies:Bool;
	public function cancel():Void;
}

@:noCompletion class _HTTPRequest_Bytes<T> extends AbstractHTTPRequest<T>
{
	public function new(uri:String = null) super(uri);

	public override function load(uri:String = null):Future<T> return super.load(uri);
}

@:noCompletion class _HTTPRequest_String<T> extends AbstractHTTPRequest<T>
{
	public function new(uri:String = null) super(uri);

	public override function load(uri:String = null):Future<T> return super.load(uri);

	override private function fromBytes(bytes:Bytes):T
	{
		#if (lime >= "8.4.0-rc.1")
		// A leading UTF-8 byte order mark marks the encoding and is not part of the text (the Encoding Standard)
		if (bytes.length >= 3 && bytes.get(0) == 0xEF && bytes.get(1) == 0xBB && bytes.get(2) == 0xBF)
			return cast bytes.getString(3, bytes.length - 3);
		#end
		return cast bytes.toString();
	}

	#if (js && flight_esm)
	override private function emptyResponse():T return cast "";

	override private function decodeResponse(bytes:Bytes, contentType:String):T
	{
		var encoding = "utf-8";
		if (bytes.length >= 2 && bytes.getUInt16(0) == 0xFEFF)
			encoding = "utf-16le";
		else if (bytes.length >= 2 && bytes.getUInt16(0) == 0xFFFE)
			encoding = "utf-16be";
		else if (!(bytes.length >= 3 && bytes.getUInt16(0) == 0xBBEF && bytes.get(2) == 0xBF) && contentType != null)
		{
			final charset = ~/;\s*charset\s*=\s*(?:"([^"]+)"|([^;\s]+))/i;
			if (charset.match(contentType)) encoding = charset.matched(1) ?? charset.matched(2);
		}
		final decoder = try new TextDecoder(encoding) catch (_:Dynamic) new TextDecoder();
		return cast decoder.decode(bytes.getData());
	}
	#end
}
