import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import flighthost.NativeURLRequest.NativeCurl;
import haxe.crypto.Crc32;
import openfl.events.Event;
import openfl.events.ProgressEvent;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLRequest;
import openfl.net.URLRequestHeader;
import openfl.net.URLRequestMethod;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;

#if openfl_flight_native_host
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
#end

/**
	URLLoader against responses written byte for byte, as HTTP/1.1 servers may send them, checked against what Flash's
	URLLoader gives: the body a chunked response carries, the final response after an interim one, header values
	without a space after the colon, a 303 that turns a POST into a GET without its content, credentials given in
	the URL, text that begins with a byte order mark, a gzip body, and HTTPS. The desktop host makes these requests
	through curl (NativeURLRequest).

	A gzip body is given decoded, as Flash and browsers give it, while bytesLoaded and bytesTotal count the bytes
	received against Content-Length, as a browser's XMLHttpRequest progress counts them; the last progress event has
	bytesLoaded equal to bytesTotal. HTTPS with a certificate nothing trusts fails with an IOErrorEvent, as Flash's does.
**/
#if cpp
@:cppFileCode("#include <signal.h>")
#end
class NativeURLLoaderWireProbe
{
	static var port = 0;
	static var securePort = 0;
	// Lime 8.4's HTTPSTest certificate and key (MIT), for 127.0.0.1 and localhost, valid until 2076
	static inline var CERTIFICATE = "-----BEGIN CERTIFICATE-----
MIIBsDCCAVagAwIBAgIUGR3QRr79uih3MqXR2uAlGqfbmAQwCgYIKoZIzj0EAwIw
IDEeMBwGA1UEAwwVTGltZSBUZXN0IFNlbGYtU2lnbmVkMCAXDTI2MTAxNTE5Mzcw
OFoYDzIwNzYxMDAyMTkzNzA4WjAgMR4wHAYDVQQDDBVMaW1lIFRlc3QgU2VsZi1T
aWduZWQwWTATBgcqhkjOPQIBBggqhkjOPQMBBwNCAASqoO5mdmxG2B/4J2EHYIXS
FfvRHwCJnMAM6s3fEJVLipp5LJigXKpo9NWsyXzk3RwjlEZdCpFCH1YSyCxFZEsB
o2wwajAdBgNVHQ4EFgQUob3kACTHSTf75UBqkAwK8++L+BowHwYDVR0jBBgwFoAU
ob3kACTHSTf75UBqkAwK8++L+BowGgYDVR0RBBMwEYcEfwAAAYIJbG9jYWxob3N0
MAwGA1UdEwEB/wQCMAAwCgYIKoZIzj0EAwIDSAAwRQIhALg0rTo74ciicXQpMBWl
bj+AMAdPAdRyzLj4Yv4KHVidAiA17zLY08EiVBhHbnHpDXECSDF4SK8SUxvKO5PC
o61E2Q==
-----END CERTIFICATE-----
";
	static inline var KEY = "-----BEGIN PRIVATE KEY-----
MIGHAgEAMBMGByqGSM49AgEGCCqGSM49AwEHBG0wawIBAQQgxvJYHbF2cTff9Ioc
PKqf8CCw9P3170ZtZ23TinTzj+ChRANCAASqoO5mdmxG2B/4J2EHYIXSFfvRHwCJ
nMAM6s3fEJVLipp5LJigXKpo9NWsyXzk3RwjlEZdCpFCH1YSyCxFZEsB
-----END PRIVATE KEY-----
";
	static final GZIP_TEXT = [for (i in 0...200) "gzip line " + i].join("\n");
	static final requests = new Array<RecordedRequest>();
	static final recorded = new Mutex();

	static function main():Void
	{
		var listener = new Socket();
		listener.bind(new Host("127.0.0.1"), 0);
		listener.listen(8);
		port = listener.host().port;
		Thread.create(() -> serve(listener));
		var base = "http://127.0.0.1:" + port;

		#if (cpp && !windows)
		// curl hangs up on a certificate it rejects, and hxcpp sends TLS without MSG_NOSIGNAL (as Lime's HTTPSTest)
		untyped __cpp__("signal(SIGPIPE, SIG_IGN)");
		#end
		var secure = new sys.ssl.Socket();
		secure.verifyCert = false;
		secure.setCertificate(sys.ssl.Certificate.fromString(CERTIFICATE), sys.ssl.Key.readPEM(KEY, false));
		secure.bind(new Host("127.0.0.1"), 0);
		secure.listen(4);
		securePort = secure.host().port;
		Thread.create(() -> serveSecure(secure));
		var secureBase = "https://127.0.0.1:" + securePort;

		#if openfl_flight_native_host
		var backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? FlightDesktopBackend.WINIT : FlightDesktopBackend.SDL;
		// The storage directory, as the first argument
		var host = new FlightDesktopHost("Native HTTP wire test", 160, 100, true, Sys.args()[0], "http-wire-test", backend);
		#end
		var done = false;
		var cases:Array<(Void->Void)->Void> = [
			next -> load(base + "/chunked", null, (loader, status) -> {
				expect("a chunked body with extensions and a trailer", "first second, longer than the first third", loader.data);
				next();
			}),
			next -> load(base + "/interim", null, (loader, status) -> {
				expect("the final response after a 103", "final", loader.data);
				expect("the final status", "200", Std.string(status.status));
				expect("the final response's header", "yes", header(status, "X-Final"));
				expect("the interim response's header", "null", Std.string(header(status, "X-Interim")));
				next();
			}),
			next -> load(base + "/headers", null, (loader, status) -> {
				expect("a value after a colon with no space", "value", header(status, "X-Tight"));
				expect("a value holding a colon", "one: two", header(status, "X-Note"));
				next();
			}),
			next -> {
				var request = new URLRequest(base + "/see-other");
				request.method = URLRequestMethod.POST;
				request.contentType = "text/plain";
				request.data = "posted content";
				load(null, request, (loader, status) -> {
					var followed = last("/other");
					expect("the 303 followed with", "GET", followed.method);
					expect("the GET's Content-Type", "null", Std.string(followed.header("content-type")));
					expect("the GET's Content-Length", "null", Std.string(followed.header("content-length")));
					expect("the GET's content", "0", Std.string(followed.body.length));
					next();
				});
			},
			next -> load("http://user:secret@127.0.0.1:" + port + "/credentials", null, (loader, status) -> {
				expect("credentials from the URL", "Basic dXNlcjpzZWNyZXQ=", last("/credentials").header("authorization"));
				next();
			}),
			next -> load(base + "/bom", null, (loader, status) -> {
				expect("text after a byte order mark", "héllo", loader.data);
				next();
			}),
			next -> load(base + "/gzip", null, (loader, status) -> {
				expect("a gzip body, decoded", GZIP_TEXT, loader.data);
				var length = Std.parseInt(header(status, "Content-Length"));
				expect("bytesTotal after a gzip body", Std.string(length), loader.bytesTotal);
				expect("bytesLoaded after a gzip body", Std.string(length), loader.bytesLoaded);
				var events = progressOf(loader);
				var lastEvent = events[events.length - 1];
				expect("the last progress event's bytes", length + "/" + length, lastEvent.bytesLoaded + "/" + lastEvent.bytesTotal);
				for (event in events)
					if (event.bytesLoaded > event.bytesTotal && event.bytesTotal > 0) throw new haxe.Exception("progress passed bytesTotal");
				next();
			}),
			next -> {
				// A certificate nothing trusts: the load fails
				var loader = new URLLoader();
				loader.addEventListener(Event.COMPLETE, _ -> throw new haxe.Exception("HTTPS with an untrusted certificate loaded"));
				loader.addEventListener(IOErrorEvent.IO_ERROR, _ -> next());
				loader.load(new URLRequest(secureBase + "/secure"));
			},
			next -> {
				// The same server, its certificate trusted
				var file = Sys.getEnv("TMPDIR") ?? "/tmp";
				file = file + "/openfl-wire-" + securePort + ".pem";
				sys.io.File.saveContent(file, CERTIFICATE);
				NativeCurl.certificateFile = file;
				load(secureBase + "/secure", null, (loader, status) -> {
					NativeCurl.certificateFile = null;
					sys.FileSystem.deleteFile(file);
					expect("an HTTPS body", "secure", loader.data);
					next();
				});
			}
		];
		function run(index:Int):Void
		{
			if (index == cases.length)
			{
				done = true;
				Sys.println("OPENFL_NATIVE_HTTP_WIRE_OK");
				return;
			}
			cases[index](() -> run(index + 1));
		}
		run(0);

		#if openfl_flight_native_host
		try
		{
			var deadline = Sys.time() + 10;
			while (!done && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.005);
			if (!done) throw new haxe.Exception("The HTTP wire test timed out");
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		#end
	}

	static final progress = new Map<URLLoader, Array<ProgressEvent>>();

	static function progressOf(loader:URLLoader):Array<ProgressEvent>
	{
		return progress.get(loader) ?? [];
	}

	static function load(url:String, request:URLRequest, check:URLLoader->HTTPStatusEvent->Void):Void
	{
		var loader = new URLLoader();
		progress.set(loader, []);
		loader.addEventListener(ProgressEvent.PROGRESS, event -> progress.get(loader).push(event));
		var status:HTTPStatusEvent = null;
		loader.addEventListener(HTTPStatusEvent.HTTP_RESPONSE_STATUS, event -> status = event);
		loader.addEventListener(IOErrorEvent.IO_ERROR, event -> throw new haxe.Exception((url ?? request.url) + ": " + event.text));
		loader.addEventListener(Event.COMPLETE, _ -> check(loader, status));
		loader.load(request ?? new URLRequest(url));
	}

	static function header(status:HTTPStatusEvent, name:String):String
	{
		for (header in status.responseHeaders)
			if (header.name.toLowerCase() == name.toLowerCase()) return header.value;
		return null;
	}

	static function expect(what:String, expected:String, actual:Dynamic):Void
	{
		if (Std.string(actual) != expected) throw new haxe.Exception(what + ": expected " + expected + " but got " + Std.string(actual));
	}

	static function last(path:String):RecordedRequest
	{
		recorded.acquire();
		var found = [for (request in requests) if (request.path == path) request];
		recorded.release();
		if (found.length == 0) throw new haxe.Exception("No request was made for " + path);
		return found[found.length - 1];
	}

	static function serve(listener:Socket):Void
	{
		while (true)
		{
			var connection = listener.accept();
			try
			{
				var request = RecordedRequest.read(connection);
				recorded.acquire();
				requests.push(request);
				recorded.release();
				var response = respond(request.path);
				connection.output.writeFullBytes(response, 0, response.length);
				connection.output.flush();
			}
			catch (_:Dynamic) {}
			try connection.close() catch (_:Dynamic) {}
		}
	}

	static function serveSecure(listener:sys.ssl.Socket):Void
	{
		while (true)
		{
			var connection = try listener.accept() catch (_:Dynamic) continue;
			Thread.create(() -> {
				try
				{
					connection.handshake();
					while (connection.input.readLine() != "") {}
					connection.output.writeString("HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 6\r\n\r\nsecure");
					connection.output.flush();
				}
				catch (_:Dynamic) {}
				try connection.close() catch (_:Dynamic) {}
			});
		}
	}

	/** A gzip member (RFC 1952) of `text`: its raw deflate stream between the header and the CRC-32 and length **/
	static function gzip(text:String):Bytes
	{
		var data = Bytes.ofString(text);
		var zlib = haxe.zip.Compress.run(data, 9);
		var buffer = new BytesBuffer();
		for (byte in [0x1F, 0x8B, 8, 0, 0, 0, 0, 0, 0, 0xFF]) buffer.addByte(byte);
		buffer.addBytes(zlib, 2, zlib.length - 6);
		buffer.addInt32(Crc32.make(data));
		buffer.addInt32(data.length);
		return buffer.getBytes();
	}

	static function respond(path:String):Bytes
	{
		inline function text(status:String, extra:Array<String>, body:String):Bytes
		{
			var content = Bytes.ofString(body);
			var head = ["HTTP/1.1 " + status, "Content-Length: " + content.length, "Connection: close"].concat(extra).join("\r\n") + "\r\n\r\n";
			var buffer = new BytesBuffer();
			buffer.addString(head);
			buffer.add(content);
			return buffer.getBytes();
		}
		return switch (path)
		{
			case "/chunked":
				// RFC 9112 section 7.1: chunk extensions after the size, and a trailer section after the last chunk
				Bytes.ofString("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n"
					+ "6;name=value\r\nfirst \r\n1E;quoted=\"a;b\"\r\nsecond, longer than the first \r\n5\r\nthird\r\n0\r\nX-Checksum: 1234\r\n\r\n");
			case "/interim":
				var interim = Bytes.ofString("HTTP/1.1 103 Early Hints\r\nX-Interim: yes\r\n\r\n");
				var buffer = new BytesBuffer();
				buffer.add(interim);
				buffer.add(text("200 OK", ["X-Final: yes"], "final"));
				buffer.getBytes();
			case "/headers":
				text("200 OK", ["X-Tight:value", "X-Note: one: two"], "ok");
			case "/gzip":
				var content = gzip(GZIP_TEXT);
				var buffer = new BytesBuffer();
				buffer.addString("HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Encoding: gzip\r\nContent-Length: " + content.length
					+ "\r\nConnection: close\r\n\r\n");
				buffer.add(content);
				buffer.getBytes();
			case "/see-other":
				text("303 See Other", ["Location: /other"], "");
			case "/bom":
				var body = new BytesBuffer();
				for (byte in [0xEF, 0xBB, 0xBF]) body.addByte(byte);
				body.addString("héllo");
				var content = body.getBytes();
				var buffer = new BytesBuffer();
				buffer.addString("HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: " + content.length + "\r\nConnection: close\r\n\r\n");
				buffer.add(content);
				buffer.getBytes();
			default:
				text("200 OK", [], "ok");
		}
	}
}

private class RecordedRequest
{
	public var method:String;
	public var path:String;
	public var headers = new Map<String, String>();
	public var body:Bytes;

	public function new() {}

	public function header(name:String):String
	{
		return headers.get(name.toLowerCase());
	}

	public static function read(connection:Socket):RecordedRequest
	{
		var request = new RecordedRequest();
		var line = connection.input.readLine();
		var parts = line.split(" ");
		request.method = parts[0];
		request.path = parts[1].split("?")[0];
		while (true)
		{
			line = connection.input.readLine();
			if (line == "") break;
			var colon = line.indexOf(":");
			if (colon > 0) request.headers.set(StringTools.trim(line.substr(0, colon)).toLowerCase(), StringTools.trim(line.substr(colon + 1)));
		}
		var length = request.headers.exists("content-length") ? Std.parseInt(request.headers.get("content-length")) : 0;
		request.body = Bytes.alloc(length);
		if (length > 0) connection.input.readFullBytes(request.body, 0, length);
		return request;
	}
}
