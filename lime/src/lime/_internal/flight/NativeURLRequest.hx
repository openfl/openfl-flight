package lime._internal.flight;

#if (hl || cpp)
import lime._internal.flight.CurlNative.CurlNativeMulti;
import haxe.crypto.Base64;
import haxe.io.Bytes;
import haxe.io.BytesOutput;
import haxe.io.Path;
import sys.io.File;
import sys.thread.Mutex;
import sys.thread.Thread;

/** The native request worker. Callbacks run on the calling thread. **/
@:noCompletion
class NativeURLRequest
{
	// Lime 8.4.0 stops a redirect loop where curl does (CURLOPT_MAXREDIRS defaults to 30), so the 31st response fails
	private static inline var MAX_REDIRECTS = 30;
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
		// RFC 9110 section 10.1.3: a redirected request says where it came from, as curl's CURLOPT_AUTOREFERER, which
		// Lime sets, has it do
		var referer:String = null;
		for (_ in 0...MAX_REDIRECTS + 1)
		{
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			var response = send(url, method, body, request, progress, crossOrigin, dropContentHeaders, credentials, referer);
			var location = getHeader(response.headers, "location");
			if (request.redirect != "follow" || location == null || !isRedirect(response.status)) return response;
			var target = redirectURL(url, location);
			final fragment = url.indexOf("#");
			referer = fragment < 0 ? url : url.substr(0, fragment);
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
			crossOrigin:Bool, dropContentHeaders:Bool, credentials:String, ?referer:String):NativeURLResponse
	{
		var schemeEnd = url.indexOf(":");
		url = url.substring(0, schemeEnd).toLowerCase() + url.substr(schemeEnd);
		var target = ~/^(https?):\/\/([A-Za-z0-9._-]+)(:[0-9]+)?([\/?][^\r\n\t ]*)?$/;
		if (!target.match(url))
			throw new haxe.Exception("Invalid HTTP URL");
		var secure = target.matched(1) == "https";
		var host = target.matched(2).toLowerCase();
		var resource = target.matched(4);
		var path = resource != null && StringTools.startsWith(resource, "/") ? resource.split("?")[0] : "/";

		// Each header is sent as given. Curl's own Expect, Accept and form Content-Type are left out unless asked for,
		// so a request carries what the application set
		var lines:Array<String> = [];
		var explicitCookie = false;
		var explicitAuthorization = false;
		var explicitContentType = false;
		var explicitAccept = false;
		var explicitReferer = false;
		for (name in Reflect.fields(request.headers))
		{
			var value:String = Reflect.field(request.headers, name);
			if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(name) || value == null || ~/[\r\n]/.match(value))
				throw new haxe.Exception("Invalid HTTP request header");
			var lower = name.toLowerCase();
			if (dropContentHeaders && StringTools.startsWith(lower, "content-")) continue;
			switch (lower)
			{
				case "content-length", "connection", "host", "transfer-encoding", "expect", "accept-encoding":
					continue;
				case "authorization", "cookie", "proxy-authorization" if (crossOrigin):
					continue;
				case "cookie":
					explicitCookie = true;
				case "authorization":
					explicitAuthorization = true;
				case "content-type":
					explicitContentType = true;
				case "accept":
					explicitAccept = true;
				case "referer":
					explicitReferer = true;
				default:
			}
			// Curl sends a header given with no value only when it ends in a semicolon
			lines.push(value == "" ? name + ";" : name + ": " + value);
		}
		if (credentials != null && !explicitAuthorization && !crossOrigin) lines.push("Authorization: " + credentials);
		if (referer != null && !explicitReferer) lines.push("Referer: " + referer);
		if (request.manageCookies && !explicitCookie)
		{
			var cookie = NativeCookieJar.header(host, path, secure);
			if (cookie != null) lines.push("Cookie: " + cookie);
		}
		if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(method)) throw new haxe.Exception("Invalid HTTP method");
		var content:Bytes = body == null ? null : Std.isOfType(body, Bytes) ? cast body : Bytes.ofString(Std.string(body));
		lines.push("Expect:");
		if (!explicitAccept) lines.push("Accept:");
		if (content != null && !explicitContentType) lines.push("Content-Type:");
		lines.push("Connection: close");

		NativeCurl.ready();
		var curl = new CurlNative();
		if (!curl.available()) throw new haxe.Exception("The HTTP transport could not be created");
		var multi = new CurlNativeMulti();
		try
		{
			check(curl.setString(NativeCurl.URL, url));
			check(curl.setNumber(NativeCurl.NOSIGNAL, 1));
			check(curl.setNumber(NativeCurl.CONNECTTIMEOUT_MS, request.timeoutMs > 0 ? request.timeoutMs : 30000));
			// Content is decoded as browsers and Flash decode it; the transfer counts stay the bytes received
			check(curl.setString(NativeCurl.ACCEPT_ENCODING, ""));
			if (NativeCurl.certificateFile != null) check(curl.setString(NativeCurl.CAINFO, NativeCurl.certificateFile));
			if (request.verifyCertificates == false)
			{
				check(curl.setNumber(NativeCurl.SSL_VERIFYPEER, 0));
				check(curl.setNumber(NativeCurl.SSL_VERIFYHOST, 0));
			}
			if (method == "HEAD") check(curl.setNumber(NativeCurl.NOBODY, 1));
			else if (content != null)
			{
				// RFC 9110 section 8.6: the length is sent with any content, even none
				check(curl.setBytes(NativeCurl.POSTFIELDS, content));
				if (method != "POST") check(curl.setString(NativeCurl.CUSTOMREQUEST, method));
			}
			else if (method != "GET") check(curl.setString(NativeCurl.CUSTOMREQUEST, method));
			check(curl.setList(NativeCurl.HTTPHEADER, lines));
			check(curl.setCallback(NativeCurl.WRITEFUNCTION, true));
			check(curl.setCallback(NativeCurl.HEADERFUNCTION, true));
			check(curl.setCallback(NativeCurl.XFERINFOFUNCTION, true));
			if (multi.add(curl) != 0) throw new haxe.Exception("The HTTP transfer could not be started");

			var output = new BytesOutput();
			var headerText = new StringBuf();
			var reportedLoaded = -1.0;
			var reportedSent = -1.0;
			var result = -1;
			// The timeout is how long the request may go without data, as Lime's and Flash's idleTimeout are, not a
			// limit on the whole transfer as curl's TIMEOUT_MS is
			var lastActivity = haxe.Timer.stamp();
			var lastSent = 0.0;
			while (true)
			{
				if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
				multi.wait(50);
				multi.perform();
				var received = curl.read(false);
				if (received != null && received.length > 0) output.write(received);
				var headerBytes = curl.read(true);
				if (headerBytes != null && headerBytes.length > 0) headerText.add(headerBytes.toString());
				var sentNow = curl.progress(true, 3);
				var active = (received != null && received.length > 0) || (headerBytes != null && headerBytes.length > 0) || sentNow != lastSent;
				lastSent = sentNow;
				if (active) lastActivity = haxe.Timer.stamp();
				else if (request.timeoutMs > 0 && (haxe.Timer.stamp() - lastActivity) * 1000 > request.timeoutMs)
					throw new haxe.Exception("Timeout was reached");
				var sent = curl.progress(true, 3);
				if (request.uploadProgress != null && sent != reportedSent && sent > 0)
				{
					reportedSent = sent;
					request.uploadProgress(Std.int(sent), Std.int(curl.progress(true, 2)));
				}
				var loaded = curl.progress(true, 1);
				// Only the body the load gives is downloaded: not that of a redirect on the way, nor a HEAD's
				if (loaded != reportedLoaded && loaded > 0 && method != "HEAD" && !leadsElsewhere(request, headerText.toString()))
				{
					reportedLoaded = loaded;
					progress(Std.int(loaded), Std.int(curl.progress(true, 0)));
				}
				var done = multi.read([curl]);
				if (done != null)
				{
					result = done.code;
					break;
				}
			}
			var received = curl.read(false);
			if (received != null && received.length > 0) output.write(received);
			var headerBytes = curl.read(true);
			if (headerBytes != null && headerBytes.length > 0) headerText.add(headerBytes.toString());

			if (result != 0)
			{
				var message = CurlNative.strerror(result);
				throw new haxe.Exception(message == null ? "HTTP transfer error " + result : message);
			}

			// A header section is ended by an empty line, which curl passes on as one. A connection closed before it
			// is an incomplete response, which curl itself lets through with no body
			var headers = parseHeaders(headerText.toString());
			if (headers == null) throw new haxe.Exception("Incomplete HTTP response headers");

			// The header section of the last response: interim responses and their headers come before it
			var status = Std.int(curl.infoNumber(NativeCurl.RESPONSE_CODE));
			if (request.manageCookies)
			{
				for (header in headers)
					if (header.name.toLowerCase() == "set-cookie") NativeCookieJar.receive(host, path, secure, header.value);
			}
			var data = output.getBytes();
			var total = curl.progress(true, 0);
			// The transfer ends with a report of the bytes it received, of a stated length or not
			if (reportedLoaded > 0 && total > 0 && reportedLoaded != total) progress(Std.int(total), Std.int(total));
			multi.remove(curl);
			curl.close();
			@:privateAccess multi.close();
			var ok = status >= 200 && status < 400;
			return {body: data, headers: headers, ok: ok, status: status, statusText: ok ? "" : 'Http Error #$status', url: url};
		}
		catch (error:Dynamic)
		{
			multi.remove(curl);
			curl.close();
			@:privateAccess multi.close();
			if (cancellation.isCancelled()) throw new haxe.Exception("Request cancelled");
			throw error;
		}
	}

	private static function check(code:Int):Void
	{
		if (code != 0) throw new haxe.Exception(CurlNative.strerror(code) ?? "HTTP option error " + code);
	}

	/**
		The fields of the last response's header section in `text`, which holds every header line curl passed on:
		interim responses come first, and a chunked body's trailer section after the empty line that ends the header
		section. Null when that empty line never came.
	**/
	private static function parseHeaders(text:String):Array<{name:String, value:String}>
	{
		var lines = ~/\r?\n/g.split(text);
		// Only lines ended by a line break are whole; what follows the last break is part of a line, or nothing
		lines.pop();
		var start = -1;
		for (index in 0...lines.length)
			if (StringTools.startsWith(lines[index], "HTTP/")) start = index;
		if (start < 0) return null;
		var headers:Array<{name:String, value:String}> = [];
		for (index in start + 1...lines.length)
		{
			var line = lines[index];
			if (line == "") return headers;
			// RFC 9112 section 5.1: field-name ":" OWS field-value OWS, where the value may hold colons
			var colon = line.indexOf(":");
			if (colon <= 0) continue;
			var name = StringTools.trim(line.substr(0, colon));
			if (!~/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.match(name)) continue;
			headers.push({name: name, value: StringTools.trim(line.substr(colon + 1))});
		}
		return null;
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
		if (~/^file:/i.match(path))
		{
			// RFC 8089: file:/path, file:///path and file://localhost/path name this machine's file; a file URL
			// naming another host does not
			var rest = path.substr(5);
			if (StringTools.startsWith(rest, "//"))
			{
				var slash = rest.indexOf("/", 2);
				var authority = slash < 0 ? rest.substr(2) : rest.substring(2, slash);
				if (authority != "" && authority.toLowerCase() != "localhost") throw new haxe.Exception("The file URL names another host");
				rest = slash < 0 ? "/" : rest.substr(slash);
			}
			path = decodePath(rest);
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

	// Whether the last response's headers so far are those of a redirect that is followed, whose body is dropped
	private static function leadsElsewhere(request:NativeURLRequestOptions, headers:String):Bool
	{
		if (request.redirect != "follow") return false;
		final lower = headers.toLowerCase();
		final start = lower.lastIndexOf("http/");
		if (start < 0) return false;
		final last = lower.substr(start);
		final status = Std.parseInt(last.substr(last.indexOf(" ") + 1, 3));
		return status != null && isRedirect(status) && last.indexOf("\nlocation:") >= 0;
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

/** Set from the calling thread; the transfer loop checks it between waits of 50 ms **/
private class RequestCancellation
{
	private final mutex = new Mutex();
	private var cancelled = false;

	public function new() {}

	public function cancel():Void
	{
		mutex.acquire();
		cancelled = true;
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

/** The curl options and information the transport uses, with Lime's values (lime.net.curl.CURLOption and CURLInfo) **/
@:noCompletion
class NativeCurl
{
	public static inline var URL = 10002;
	public static inline var NOSIGNAL = 99;
	public static inline var CONNECTTIMEOUT_MS = 156;
	public static inline var TIMEOUT_MS = 155;
	public static inline var ACCEPT_ENCODING = 10102;
	public static inline var CAINFO = 10065;
	public static inline var SSL_VERIFYPEER = 64;
	public static inline var SSL_VERIFYHOST = 81;
	public static inline var NOBODY = 44;
	public static inline var POSTFIELDS = 10015;
	public static inline var CUSTOMREQUEST = 10036;
	public static inline var HTTPHEADER = 10023;
	public static inline var WRITEFUNCTION = 20011;
	public static inline var HEADERFUNCTION = 20079;
	public static inline var XFERINFOFUNCTION = 20219;
	public static inline var RESPONSE_CODE = 0x200002;

	/**
		A certificate file to trust in place of the platform's roots and Lime's bundled ones, for tests that serve
		HTTPS with their own certificate. Null in applications.
	**/
	public static var certificateFile:String = null;

	private static final initialization = new Mutex();
	private static var initialized = false;

	/** curl_global_init, once, before the first handle: it is not safe for two threads to run it at once **/
	public static function ready():Void
	{
		initialization.acquire();
		if (!initialized)
		{
			CurlNative.init(3);
			initialized = true;
		}
		initialization.release();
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
	/** False to skip checking an HTTPS server's certificate and address; checked unless this is false **/
	@:optional var verifyCertificates:Bool;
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
