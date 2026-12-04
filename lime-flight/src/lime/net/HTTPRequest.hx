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
#elseif (hl || cpp)
import flighthost.NativeURLRequest;
#end

#if !macro
@:genericBuild(lime._internal.macros.HTTPRequestMacro.build())
#end
class HTTPRequest<T> extends AbstractHTTPRequest<T> {}

private class AbstractHTTPRequest<T>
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
		function cancelRequest():Void
		{
			controller.abort();
			promise.error(0);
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
				settle(promise, bytes, status >= 200 && status < 400, status);
			}
			return null;
		}, _ -> {
			if (abort == cancelRequest)
			{
				abort = null;
				if (enableResponseHeaders) responseHeaders = [];
				promise.error(0);
			}
			return null;
		});
		#elseif (hl || cpp)
		final transport = new NativeURLRequest();
		function cancelRequest():Void transport.cancel();
		abort = cancelRequest;
		transport.start({
			url: request.url,
			method: method,
			headers: request.headers,
			body: request.body,
			timeoutMs: timeout,
			redirect: followRedirects ? "follow" : "manual",
			manageCookies: manageCookies
		}, promise.progress, response -> {
			if (abort != cancelRequest) return;
			abort = null;
			responseStatus = response.status;
			if (enableResponseHeaders)
				responseHeaders = [for (header in response.headers) new HTTPRequestHeader(header.name, header.value)];
			final bytes:Bytes = response.body;
			settle(promise, bytes, response.ok, response.status > 0 && bytes != null ? bytes.toString() : response.statusText);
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

	private function settle(promise:Promise<T>, bytes:Bytes, success:Bool, error:Dynamic):Void
	{
		try
		{
			responseData = bytes == null ? null : fromBytes(bytes);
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
		for (header in headers)
		{
			if (header.name.toLowerCase() == "content-type")
			{
				if (contentType == null) mimeType = header.value;
			}
			else Reflect.setField(fields, header.name, header.value);
		}
		if (mimeType != null) Reflect.setField(fields, "Content-Type", mimeType);
		#if sys
		if (userAgent != null) Reflect.setField(fields, "User-Agent", userAgent);
		#end
		return {url: url, body: body, headers: fields};
	}
}

@:noCompletion class _HTTPRequest_Bytes<T> extends AbstractHTTPRequest<T>
{
	public function new(uri:String = null) super(uri);
}

@:noCompletion class _HTTPRequest_String<T> extends AbstractHTTPRequest<T>
{
	public function new(uri:String = null) super(uri);

	override private function fromBytes(bytes:Bytes):T return cast bytes.toString();
}
