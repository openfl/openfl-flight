package flighthost;

#if (hl || cpp)
import haxe.crypto.Base64;
import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.io.Eof;
import haxe.io.Input;
import haxe.io.Output;
import haxe.io.Path;
import sys.io.File;
import sys.net.Socket;
import sys.thread.Mutex;
import sys.thread.Thread;

/** The native request worker. Callbacks run on the calling thread. **/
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
		// Upload progress is reported on the calling thread, as download progress is
		var upload = request.uploadProgress;
		if (upload != null)
		{
			request = Reflect.copy(request);
			request.uploadProgress = function(loaded, total)
			{
				events.run(function()
				{
					if (!cancellation.isCancelled()) upload(loaded, total);
				});
			};
		}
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
		// User information in the URL is sent as Basic credentials, as XMLHttpRequest and curl send it, and
		// never as part of a URL
		var credentials:String = null;
		var userInfo = ~/^(https?:\/\/)([^\/?#@]*)@/i;
		if (userInfo.match(url))
		{
			credentials = "Basic " + Base64.encode(Bytes.ofString(StringTools.urlDecode(userInfo.matched(2))));
			url = userInfo.matched(1) + url.substr(userInfo.matched(0).length);
		}
		var initial = origin(url);
		var method = request.method;
		var body = request.body;
		var dropContentHeaders = false;
		var crossOrigin = false;
		for (_ in 0...MAX_REDIRECTS + 1)
		{
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			var response = send(url, method, body, request, progress, crossOrigin, dropContentHeaders, credentials);
			var location = getHeader(response.headers, "location");
			if (request.redirect != "follow" || location == null || !isRedirect(response.status)) return response;
			var target = redirectURL(url, location);
			// Credentials go only to the initial origin. curl, and so Lime, compares each request with the initial
			// URL, so a redirect back to it sends them again; Fetch drops them for good once a redirect leaves it.
			crossOrigin = request.credentialsToInitialOrigin == true ? origin(target) != initial : crossOrigin || origin(url) != origin(target);
			url = target;
			if ((response.status == 303 && method != "HEAD") || ((response.status == 301 || response.status == 302) && method == "POST"))
			{
				// RFC 9110 section 15.4 and Fetch: the content, and the headers that describe it, are left behind
				method = "GET";
				body = null;
				dropContentHeaders = true;
			}
		}
		throw new haxe.Exception("Too many HTTP redirects");
	}

	private function send(url:String, method:String, body:Dynamic, request:NativeURLRequestOptions, progress:Int->Int->Void,
			crossOrigin:Bool, dropContentHeaders:Bool, credentials:String):NativeURLResponse
	{
		var schemeEnd = url.indexOf(":");
		url = url.substring(0, schemeEnd).toLowerCase() + url.substr(schemeEnd);
		var target = ~/^(https?):\/\/([A-Za-z0-9._-]+)(:[0-9]+)?([\/?][^\r\n\t ]*)?$/;
		if (!target.match(url))
			throw new haxe.Exception("Invalid HTTP URL");
		var secure = target.matched(1) == "https";
		var host = target.matched(2).toLowerCase();
		var portText = target.matched(3);
		var port = portText != null ? Std.parseInt(portText.substr(1)) : (secure ? 443 : 80);
		var resource = target.matched(4);
		if (resource == null || resource == "") resource = "/";
		else if (StringTools.startsWith(resource, "?")) resource = "/" + resource;
		var path = StringTools.startsWith(resource, "/") ? resource.split("?")[0] : "/";
		var timeout = request.timeoutMs > 0 ? request.timeoutMs / 1000 : 30;

		var lines = [method + " " + resource + " HTTP/1.1", "Host: " + host + (portText != null ? portText : "")];
		var explicitCookie = false;
		var explicitAuthorization = false;
		for (name in Reflect.fields(request.headers))
		{
			var value:String = Reflect.field(request.headers, name);
			if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(name) || value == null || ~/[\r\n]/.match(value))
				throw new haxe.Exception("Invalid HTTP request header");
			var lower = name.toLowerCase();
			if (dropContentHeaders && StringTools.startsWith(lower, "content-")) continue;
			switch (lower)
			{
				case "content-length", "connection", "host", "transfer-encoding":
					continue;
				case "authorization", "cookie", "proxy-authorization" if (crossOrigin):
					continue;
				case "cookie":
					explicitCookie = true;
				case "authorization":
					explicitAuthorization = true;
				default:
			}
			lines.push(name + ": " + value);
		}
		if (credentials != null && !explicitAuthorization && !crossOrigin) lines.push("Authorization: " + credentials);
		if (request.manageCookies && !explicitCookie)
		{
			var cookie = NativeCookieJar.header(host, path, secure);
			if (cookie != null) lines.push("Cookie: " + cookie);
		}
		if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(method)) throw new haxe.Exception("Invalid HTTP method");
		var content:Bytes = body == null ? null : Std.isOfType(body, Bytes) ? cast body : Bytes.ofString(Std.string(body));
		// RFC 9110 section 8.6: the length is sent with any content, even none
		if (content != null) lines.push("Content-Length: " + content.length);
		lines.push("Connection: close");

		var socket:Socket;
		#if no_ssl
		if (secure) throw new haxe.Exception("HTTPS requires the Haxe SSL runtime");
		socket = new Socket();
		#else
		socket = secure ? new sys.ssl.Socket() : new Socket();
		#end
		socket.setTimeout(timeout);
		if (!cancellation.attach(socket)) throw new haxe.Exception("Request cancelled");
		try
		{
			socket.connect(new sys.net.Host(host), port);
			var head = Bytes.ofString(lines.join("\r\n") + "\r\n\r\n");
			socket.output.writeFullBytes(head, 0, head.length);
			if (content != null) writeContent(socket.output, content, request.uploadProgress);
			socket.output.flush();
			var response = receive(socket.input, method, request, progress, host, path, secure);
			cancellation.detach();
			try socket.close() catch (_:Dynamic) {}
			response.url = url;
			return response;
		}
		catch (error:Dynamic)
		{
			cancellation.detach();
			try socket.close() catch (_:Dynamic) {}
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			throw error;
		}
	}

	private function writeContent(output:Output, content:Bytes, uploadProgress:Int->Int->Void):Void
	{
		var written = 0;
		while (written < content.length)
		{
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			var length = Std.int(Math.min(65536, content.length - written));
			output.writeFullBytes(content, written, length);
			written += length;
			if (uploadProgress != null) uploadProgress(written, content.length);
		}
	}

	private function receive(input:Input, method:String, request:NativeURLRequestOptions, progress:Int->Int->Void, host:String, path:String,
			secure:Bool):NativeURLResponse
	{
		var status = 0;
		var reason = "";
		var headers:Array<{name:String, value:String}> = [];
		while (true)
		{
			var statusLine = readLine(input);
			var parsed = ~/^HTTP\/[0-9.]+ ([0-9]{3})(?: (.*))?$/;
			if (!parsed.match(statusLine)) throw new haxe.Exception("Invalid HTTP response");
			status = Std.parseInt(parsed.matched(1));
			reason = parsed.matched(2) ?? "";
			headers = readHeaders(input);
			// RFC 9110 section 15.2: interim responses come before the final one, which is the response
			if (status < 100 || status >= 200 || status == 101) break;
		}
		var setCookies = request.manageCookies;
		for (header in headers)
			if (setCookies && header.name.toLowerCase() == "set-cookie") NativeCookieJar.receive(host, path, secure, header.value);

		var output = new ResponseOutput(progress);
		// HEAD and redirects may advertise a body that we do not need to read.
		var noBody = method == "HEAD" || status == 204 || status == 304
			|| (request.redirect == "follow" && isRedirect(status) && getHeader(headers, "location") != null);
		if (!noBody)
		{
			var encoding = getHeader(headers, "transfer-encoding");
			var lengthText = getHeader(headers, "content-length");
			if (encoding != null && encoding.toLowerCase().indexOf("chunked") >= 0)
			{
				readChunked(input, output);
			}
			else if (lengthText != null && ~/^[0-9]+$/.match(StringTools.trim(lengthText)))
			{
				var length = Std.parseInt(StringTools.trim(lengthText));
				output.prepare(length);
				copy(input, output, length);
			}
			else
			{
				copy(input, output, -1);
			}
		}
		var result = output.getBytes();
		if (result.length > 0) output.report();
		var ok = status >= 200 && status < 400;
		return {body: result, headers: headers, ok: ok, status: status, statusText: ok ? "" : 'Http Error #$status', url: null};
	}

	private function readHeaders(input:Input):Array<{name:String, value:String}>
	{
		var headers:Array<{name:String, value:String}> = [];
		while (true)
		{
			var line = readLine(input);
			if (line == "") return headers;
			// RFC 9112 section 5.1: field-name ":" OWS field-value OWS, where the value may hold colons
			var colon = line.indexOf(":");
			if (colon <= 0) continue;
			var name = StringTools.trim(line.substr(0, colon));
			if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(name)) continue;
			headers.push({name: name, value: StringTools.trim(line.substr(colon + 1))});
		}
	}

	private function readChunked(input:Input, output:ResponseOutput):Void
	{
		while (true)
		{
			var sizeLine = readLine(input);
			// RFC 9112 section 7.1: a chunk size may be followed by extensions after a semicolon
			var semicolon = sizeLine.indexOf(";");
			var sizeText = StringTools.trim(semicolon >= 0 ? sizeLine.substr(0, semicolon) : sizeLine);
			if (!~/^[0-9A-Fa-f]+$/.match(sizeText)) throw new haxe.Exception("Invalid chunked HTTP response");
			var size = Std.parseInt("0x" + sizeText);
			if (size == 0)
			{
				// The trailer section, ended by an empty line
				readHeaders(input);
				return;
			}
			copy(input, output, size);
			readLine(input);
		}
	}

	private function copy(input:Input, output:ResponseOutput, length:Int):Void
	{
		var buffer = Bytes.alloc(65536);
		var remaining = length;
		while (length < 0 || remaining > 0)
		{
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			var count = 0;
			try
			{
				count = input.readBytes(buffer, 0, length < 0 ? buffer.length : Std.int(Math.min(buffer.length, remaining)));
			}
			catch (_:Eof)
			{
				if (length < 0) return;
				throw new haxe.Exception("Incomplete HTTP response");
			}
			if (count <= 0)
			{
				if (length < 0) return;
				throw new haxe.Exception("Incomplete HTTP response");
			}
			output.writeFullBytes(buffer, 0, count);
			remaining -= count;
		}
	}

	private function readLine(input:Input):String
	{
		var line = new StringBuf();
		while (true)
		{
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			var byte = try input.readByte() catch (_:Eof) throw new haxe.Exception("Incomplete HTTP response headers");
			if (byte == "\n".code) break;
			if (line.length > 65536) throw new haxe.Exception("HTTP response line too long");
			line.addChar(byte);
		}
		var text = line.toString();
		return StringTools.endsWith(text, "\r") ? text.substr(0, text.length - 1) : text;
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

	private static function getHeader(headers:Array<{name:String, value:String}>, key:String):String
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
	/** Upload progress, reported as the content is written **/
	@:optional var uploadProgress:Int->Int->Void;
	/** Whether credentials follow curl's rule, sent to the initial origin again, or Fetch's **/
	@:optional var credentialsToInitialOrigin:Bool;
}

@:noCompletion
typedef NativeURLResponse =
{
	var body:Dynamic;
	var headers:Array<{name:String, value:String}>;
	var ok:Bool;
	var status:Int;
	var statusText:String;
	var url:String;
}
#end
