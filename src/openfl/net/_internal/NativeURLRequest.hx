package openfl.net._internal;

#if (hl || cpp)
import haxe.crypto.Base64;
import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.io.Eof;
import haxe.io.Input;
import haxe.io.Output;
import haxe.io.Path;
import openfl.net.URLRequestHeader;
import openfl.utils._internal.NativeWorkerLoop;
import sys.Http;
import sys.io.File;
import sys.net.Socket;
import sys.thread.Mutex;
import sys.thread.Thread;

/** The native request worker. Only the calling thread dispatches OpenFL events. **/
@:noCompletion
class NativeURLRequest
{
	private static inline var MAX_REDIRECTS = 20;
	private final cancellation = new RequestCancellation();

	public function new() {}

	public function cancel():Void
	{
		cancellation.cancel();
	}

	public function start(request:NativeURLRequestOptions, progress:Int->Int->Void, complete:NativeURLResponse->Void):Void
	{
		var events = NativeWorkerLoop.current();
		events.promise();
		try
		{
			Thread.create(function()
			{
				var response:NativeURLResponse;
				try
				{
					response = load(request, function(loaded, total)
					{
						events.run(function()
						{
							if (!cancellation.isCancelled()) progress(loaded, total);
						});
					});
				}
				catch (error:Dynamic)
				{
					response = {body: null, headers: [], ok: false, status: 0, statusText: Std.string(error), url: request.url};
				}
				events.runPromised(function()
				{
					if (!cancellation.isCancelled()) complete(response);
				});
			});
		}
		catch (error:Dynamic)
		{
			var response:NativeURLResponse = {body: null, headers: [], ok: false, status: 0, statusText: Std.string(error), url: request.url};
			events.runPromised(function()
			{
				if (!cancellation.isCancelled()) complete(response);
			});
		}
	}

	private function load(request:NativeURLRequestOptions, progress:Int->Int->Void):NativeURLResponse
	{
		if (request.url == null) throw new haxe.Exception("The URI must not be null");
		var url = withoutFragment(request.url);
		if (!~/^https?:\/\//i.match(url))
		{
			var body = readLocal(url);
			progress(body.length, body.length);
			return {body: body, headers: [], ok: true, status: 0, statusText: "", url: url};
		}

		var method = request.method;
		var body = request.body;
		var redirected = false;
		for (_ in 0...MAX_REDIRECTS + 1)
		{
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			var response = send(url, method, body, request, progress, redirected);
			var location = getHeader(response.headers, "location");
			if (request.redirect != "follow" || location == null || !isRedirect(response.status)) return response;

			var target = redirectURL(url, location);
			redirected = redirected || origin(url) != origin(target);
			url = target;
			if ((response.status == 303 && method != "HEAD") || ((response.status == 301 || response.status == 302) && method == "POST"))
			{
				method = "GET";
				body = null;
			}
		}
		throw new haxe.Exception("Too many HTTP redirects");
	}

	private function send(url:String, method:String, body:Dynamic, request:NativeURLRequestOptions, progress:Int->Int->Void,
			crossOrigin:Bool):NativeURLResponse
	{
		var schemeEnd = url.indexOf(":");
		url = url.substring(0, schemeEnd).toLowerCase() + url.substr(schemeEnd);
		var target = ~/^(https?):\/\/([A-Za-z0-9._-]+)(:[0-9]+)?([\/?][^\r\n\t ]*)?$/;
		if (!target.match(url))
			throw new haxe.Exception("Invalid HTTP URL");
		var secure = target.matched(1) == "https";
		var host = target.matched(2).toLowerCase();
		var path = target.matched(4);
		path = path != null && StringTools.startsWith(path, "/") ? path.split("?")[0] : "/";
		var http = new RequestHttp(url, cancellation);
		http.cnxTimeout = request.timeoutMs > 0 ? request.timeoutMs / 1000 : 30;
		http.noShutdown = true;
		var explicitCookie = false;
		for (name in Reflect.fields(request.headers))
		{
			var value:String = Reflect.field(request.headers, name);
			if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(name) || value == null || ~/[\r\n]/.match(value))
				throw new haxe.Exception("Invalid HTTP request header");
			switch (name.toLowerCase())
			{
				case "content-length", "connection", "host", "transfer-encoding":
					continue;
				case "authorization", "cookie", "proxy-authorization" if (crossOrigin):
					continue;
				case "cookie":
					explicitCookie = true;
					http.addHeader(name, value);
				default:
					http.addHeader(name, value);
			}
		}
		if (request.manageCookies && !explicitCookie)
		{
			var cookie = NativeCookieJar.header(host, path, secure);
			if (cookie != null) http.addHeader("Cookie", cookie);
		}
		if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(method)) throw new haxe.Exception("Invalid HTTP method");
		if (Std.isOfType(body, Bytes))
		{
			http.setPostBytes(cast body);
		}
		else if (body != null)
		{
			http.setPostData(Std.string(body));
		}

		var socket:Socket;
		#if no_ssl
		if (secure) throw new haxe.Exception("HTTPS requires the Haxe SSL runtime");
		socket = new Socket();
		#else
		socket = secure ? new sys.ssl.Socket() : new Socket();
		#end
		socket.setTimeout(http.cnxTimeout);
		var output = new ResponseOutput(progress);
		var headers:Array<URLRequestHeader> = [];
		var status = 0;
		var message:String = null;
		var stoppedAfterHeaders = false;
		http.onStatus = function(responseStatus)
		{
			status = responseStatus;
			http.receivingHeaders = false;
			var repeated = @:privateAccess http.responseHeadersSameKey;
			for (name in http.responseHeaders.keys())
			{
				var values = repeated == null ? null : repeated.get(name);
				if (values == null) values = [http.responseHeaders[name]];
				var setCookie = request.manageCookies && name.toLowerCase() == "set-cookie";
				for (value in values)
				{
					if (setCookie) NativeCookieJar.receive(host, path, secure, value);
					headers.push(new URLRequestHeader(name, value));
				}
			}
			// HEAD and redirects may advertise a body that we do not need to read.
			stoppedAfterHeaders = method == "HEAD" || responseStatus == 204 || responseStatus == 304
				|| (request.redirect == "follow" && isRedirect(responseStatus) && getHeader(headers, "location") != null);
			if (stoppedAfterHeaders) throw new haxe.Exception("Response headers received");
		};
		http.onError = function(error) message = error;
		http.customRequest(body != null, output, socket, method);

		var result = output.getBytes();
		if (result.length > 0) output.report();
		var ok = (message == null || stoppedAfterHeaders) && status >= 200 && status < 400;
		return {body: result, headers: headers, ok: ok, status: status, statusText: ok ? "" : message, url: url};
	}

	private static function readLocal(url:String):Bytes
	{
		if (StringTools.startsWith(url, "data:"))
		{
			var separator = url.indexOf(",");
			if (separator == -1) throw new haxe.Exception("Invalid data URL");
			var data = decodePath(url.substr(separator + 1));
			return StringTools.endsWith(url.substring(0, separator), ";base64") ? Base64.decode(data) : Bytes.ofString(data);
		}

		var path = url.split("?")[0];
		if (StringTools.startsWith(path, "file://"))
		{
			path = decodePath(path.substr(7));
			#if windows
			if (~/^\/[a-zA-Z]:/.match(path)) path = path.substr(1);
			#end
		}
		else if (~/^[a-z][a-z0-9+.-]+:/i.match(path))
		{
			throw new haxe.Exception("Unsupported URL scheme");
		}
		return File.getBytes(path);
	}

	private static function decodePath(value:String):String
	{
		return StringTools.urlDecode(StringTools.replace(value, "+", "%2B"));
	}

	private static function withoutFragment(url:String):String
	{
		var hash = url.indexOf("#");
		return hash == -1 ? url : url.substr(0, hash);
	}

	private static function origin(url:String):String
	{
		var prefix = ~/^https?:\/\/[^\/?#]+/i;
		if (!prefix.match(url)) throw new haxe.Exception("Invalid HTTP redirect target");
		return prefix.matched(0);
	}

	private static function isRedirect(status:Int):Bool
	{
		return status == 301 || status == 302 || status == 303 || status == 307 || status == 308;
	}

	private static function getHeader(headers:Array<URLRequestHeader>, key:String):String
	{
		for (header in headers)
			if (header.name.toLowerCase() == key) return header.value;
		return null;
	}

	private static function redirectURL(base:String, target:String):String
	{
		target = withoutFragment(target);
		if (~/^[a-z][a-z0-9+.-]*:/i.match(target))
		{
			origin(target);
			return target;
		}
		if (StringTools.startsWith(target, "//")) return base.substring(0, base.indexOf(":") + 1) + target;
		var prefix = origin(base);
		if (StringTools.startsWith(target, "/")) return prefix + target;
		var basePath = base.substr(prefix.length).split("?")[0];
		if (target == "" || StringTools.startsWith(target, "?")) return prefix + basePath + target;
		var path = target.split("?")[0];
		return prefix + Path.normalize((basePath == "" ? "/" : Path.directory(basePath) + "/") + path) + target.substr(path.length);
	}
}

private class RequestHttp extends Http
{
	public var receivingHeaders = true;
	private final cancellation:RequestCancellation;

	public function new(url:String, cancellation:RequestCancellation)
	{
		super(url);
		this.cancellation = cancellation;
	}

	override function readHttpResponse(output:Output, socket:Socket):Void
	{
		if (!cancellation.attach(socket)) throw new haxe.Exception("Request cancelled");
		var source = socket.input;
		@:privateAccess socket.input = new RequestInput(source, this, cancellation);
		try
		{
			super.readHttpResponse(output, socket);
		}
		catch (error:Dynamic)
		{
			cancellation.detach();
			@:privateAccess socket.input = source;
			throw error;
		}
		cancellation.detach();
		@:privateAccess socket.input = source;
	}
}

private class RequestInput extends Input
{
	private final source:Input;
	private final http:RequestHttp;
	private final cancellation:RequestCancellation;

	public function new(source:Input, http:RequestHttp, cancellation:RequestCancellation)
	{
		this.source = source;
		this.http = http;
		this.cancellation = cancellation;
	}

	override public function readBytes(buffer:Bytes, position:Int, length:Int):Int
	{
		if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
		try
		{
			var count = source.readBytes(buffer, position, length);
			if (count == 0 && http.receivingHeaders) throw new haxe.Exception("Incomplete HTTP response headers");
			return count;
		}
		catch (error:Eof)
		{
			// Haxe's header reader retries an EOF indefinitely.
			if (http.receivingHeaders) throw new haxe.Exception("Incomplete HTTP response headers");
			throw error;
		}
	}
}

private class RequestCancellation
{
	private final mutex = new Mutex();
	private var cancelled = false;
	private var socket:Socket;

	public function new() {}

	public function cancel():Void
	{
		mutex.acquire();
		cancelled = true;
		if (socket != null)
		{
			// Interrupt a blocking read. The request worker still owns closing the socket.
			try socket.shutdown(true, true) catch (_:Dynamic) {}
		}
		mutex.release();
	}

	public function attach(value:Socket):Bool
	{
		mutex.acquire();
		var active = !cancelled;
		if (active) socket = value;
		mutex.release();
		return active;
	}

	public function detach():Void
	{
		mutex.acquire();
		socket = null;
		mutex.release();
	}

	public function isCancelled():Bool
	{
		mutex.acquire();
		var value = cancelled;
		mutex.release();
		return value;
	}
}

private class ResponseOutput extends BytesOutput
{
	private final progress:Int->Int->Void;
	private var loaded = 0;
	private var total = 0;
	private var reported = 0;

	public function new(progress:Int->Int->Void)
	{
		super();
		this.progress = progress;
	}

	override public function prepare(size:Int):Void
	{
		total = size;
	}

	override public function writeBytes(buffer:Bytes, position:Int, length:Int):Int
	{
		var count = super.writeBytes(buffer, position, length);
		loaded += count;
		if (loaded - reported >= 65536) report();
		return count;
	}

	public function report():Void
	{
		if (loaded == reported) return;
		reported = loaded;
		progress(loaded, total);
	}
}

@:noCompletion
typedef NativeURLRequestOptions =
{
	var url:String;
	var method:String;
	var headers:Dynamic;
	var body:Dynamic;
	var timeoutMs:Float;
	var redirect:String;
	var manageCookies:Bool;
}

@:noCompletion
typedef NativeURLResponse =
{
	var body:Dynamic;
	var headers:Array<URLRequestHeader>;
	var ok:Bool;
	var status:Int;
	var statusText:String;
	var url:String;
}
#end
