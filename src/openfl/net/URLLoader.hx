package openfl.net;

#if !flash
#if (js && flight_esm)
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.Net as FlightNet;
import flight.esm.signals.Contract as FlightSignals;
import flight.esm.types.net.Types.HostNetCapability as FlightNetHost;
import flight.esm.types.net.Types.NetProgress;
import flight.esm.types.net.Types.NetRequest;
import flight.esm.types.net.Types.NetResponse;
import js.html.AbortController;
#elseif (flight >= "0.6.0" && (hl || cpp) && !lime)
import openfl.net._internal.NativeURLRequest;
import openfl.net._internal.NativeURLRequest.NativeURLRequestOptions as NetRequest;
import openfl.net._internal.NativeURLRequest.NativeURLResponse as NetResponse;
#elseif (flight >= "0.6.0" && sys && lime)
import lime.net.HTTPRequest;
import lime.net.HTTPRequestHeader;
#else
import flight.Net as FlightNet;
import flight.Signals as FlightSignals;
import flight.types.NetProgress;
import flight.types.NetRequest;
import flight.types.NetResponse;
import flight.types.HasNetHttp as FlightNetHost;
#if (js && html5)
import flight.HostWeb as FlightHostWeb;
#elseif (clay && sys)
import flight.hostClay.HostClay as FlightHostClay;
#elseif (lime && sys)
import flight.hostLime.HostLime as FlightHostLime;
import lime.app.Application as LimeApplication;
#end
#end
import haxe.io.Bytes;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.SecurityErrorEvent;
import openfl.utils.ByteArray;

#if (flight >= "0.6.0" && sys && lime)
private typedef NetResponse = {
	var body:Dynamic;
	var headers:Array<HTTPRequestHeader>;
	var status:Int;
	var statusText:String;
	var ok:Bool;
}
#end

/**
	The URLLoader class downloads data from a URL as text, binary data, or
	URL-encoded variables. It is useful for downloading text files, XML, or
	other information to be used in a dynamic, data-driven application.

	A URLLoader object downloads all of the data from a URL before making it
	available to code in the applications. It sends out notifications about the
	progress of the download, which you can monitor through the
	`bytesLoaded` and `bytesTotal` properties, as well as
	through dispatched events.

	When loading very large video files, such as FLV's, out-of-memory errors
	may occur.

	When you use this class in Flash Player and in AIR application content
	in security sandboxes other than then application security sandbox,
	consider the following security model:


	* A SWF file in the local-with-filesystem sandbox may not load data
	from, or provide data to, a resource that is in the network sandbox.
	*  By default, the calling SWF file and the URL you load must be in
	exactly the same domain. For example, a SWF file at www.adobe.com can load
	data only from sources that are also at www.adobe.com. To load data from a
	different domain, place a URL policy file on the server hosting the
	data.


	For more information related to security, see the Flash Player Developer
	Center Topic: [Security](http://www.adobe.com/go/devnet_security_en).

	@event complete           Dispatched after all the received data is decoded
							  and placed in the data property of the URLLoader
							  object. The received data may be accessed once
							  this event has been dispatched.
	@event httpResponseStatus Dispatched if a call to the load() method
							  attempts to access data over HTTP, and Adobe AIR
							  is able to detect and return the status code for
							  the request.
	@event httpStatus         Dispatched if a call to URLLoader.load() attempts
							  to access data over HTTP. For content running in
							  Flash Player, this event is only dispatched if
							  the current Flash Player environment is able to
							  detect and return the status code for the
							  request.(Some browser environments may not be
							  able to provide this information.) Note that the
							  `httpStatus` event (if any) is sent
							  before (and in addition to) any
							  `complete` or `error`
							  event.
	@event ioError            Dispatched if a call to URLLoader.load() results
							  in a fatal error that terminates the download.
	@event open               Dispatched when the download operation commences
							  following a call to the
							  `URLLoader.load()` method.
	@event progress           Dispatched when data is received as the download
							  operation progresses.

							  Note that with a URLLoader object, it is not
							  possible to access the data until it has been
							  received completely. So, the progress event only
							  serves as a notification of how far the download
							  has progressed. To access the data before it's
							  entirely downloaded, use a URLStream object.
	@event securityError      Dispatched if a call to URLLoader.load() attempts
							  to load data from a server outside the security
							  sandbox. Also dispatched if a call to
							  `URLLoader.load()` attempts to load a
							  SWZ file and the certificate is invalid or the
							  digest string does not match the component.

	@see [Loading external data](https://books.openfl.org/openfl-developers-guide/http-communications/loading-external-data.html)
	@see [Web service requests](https://books.openfl.org/openfl-developers-guide/http-communications/web-service-requests.html)
	@see `openfl.net.URLRequest`
	@see `openfl.net.URLStream`
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class URLLoader extends EventDispatcher
{
	/**
		Indicates the number of bytes that have been loaded thus far during the
		load operation.
	**/
	public var bytesLoaded:Int;

	/**
		Indicates the total number of bytes in the downloaded data. This property
		contains 0 while the load operation is in progress and is populated when
		the operation is complete. Also, a missing Content-Length header will
		result in bytesTotal being indeterminate.
	**/
	public var bytesTotal:Int;

	/**
		The data received from the load operation. This property is populated only
		when the load operation is complete. The format of the data depends on the
		setting of the `dataFormat` property:

		If the `dataFormat` property is
		`URLLoaderDataFormat.TEXT`, the received data is a string
		containing the text of the loaded file.

		If the `dataFormat` property is
		`URLLoaderDataFormat.BINARY`, the received data is a ByteArray
		object containing the raw binary data.

		If the `dataFormat` property is
		`URLLoaderDataFormat.VARIABLES`, the received data is a
		URLVariables object containing the URL-encoded variables.
	**/
	public var data:Dynamic;

	/**
		Controls whether the downloaded data is received as text
		(`URLLoaderDataFormat.TEXT`), raw binary data
		(`URLLoaderDataFormat.BINARY`), or URL-encoded variables
		(`URLLoaderDataFormat.VARIABLES`).

		If the value of the `dataFormat` property is
		`URLLoaderDataFormat.TEXT`, the received data is a string
		containing the text of the loaded file.

		If the value of the `dataFormat` property is
		`URLLoaderDataFormat.BINARY`, the received data is a ByteArray
		object containing the raw binary data.

		If the value of the `dataFormat` property is
		`URLLoaderDataFormat.VARIABLES`, the received data is a
		URLVariables object containing the URL-encoded variables.

		@default URLLoaderDataFormat.TEXT
	**/
	public var dataFormat:URLLoaderDataFormat;

	@:noCompletion private var __loadGeneration:Int = 0;
	@:noCompletion private var __loading:Bool = false;
	#if (js && flight_esm)
	@:noCompletion private var __abortController:AbortController;
	#end
	#if (flight >= "0.6.0" && (hl || cpp) && !lime)
	@:noCompletion private var __nativeRequest:NativeURLRequest;
	#elseif (flight >= "0.6.0" && sys && lime)
	@:noCompletion private var __httpRequest:HTTPRequest<Bytes>;
	#else
	@:noCompletion private static var __netHost:FlightNetHost;
	@:noCompletion private static var __netHostResolved:Bool;
	#end

	/**
		Creates a URLLoader object.

		@param request A URLRequest object specifying the URL to download. If this
					   parameter is omitted, no load operation begins. If
					   specified, the load operation begins immediately (see the
					   `load` entry for more information).
	**/
	public function new(request:URLRequest = null)
	{
		super();

		bytesLoaded = 0;
		bytesTotal = 0;
		dataFormat = URLLoaderDataFormat.TEXT;

		if (request != null)
		{
			load(request);
		}
	}

	/**
		Closes the load operation in progress. Any load operation in progress is
		immediately terminated. If no URL is currently being streamed, an invalid
		stream error is thrown.

	**/
	public function close():Void
	{
		if (!__loading) return;
		__loadGeneration++;
		__loading = false;
		#if (js && flight_esm)
		var controller = __abortController;
		__abortController = null;
		if (controller != null) controller.abort();
		#elseif (flight >= "0.6.0" && (hl || cpp) && !lime)
		var request = __nativeRequest;
		__nativeRequest = null;
		if (request != null) request.cancel();
		#elseif (flight >= "0.6.0" && sys && lime)
		var request = __httpRequest;
		__httpRequest = null;
		if (request != null) request.cancel();
		#end
	}

	/**
		Sends and loads data from the specified URL. The data can be received as
		text, raw binary data, or URL-encoded variables, depending on the value
		you set for the `dataFormat` property. Note that the default
		value of the `dataFormat` property is text. If you want to send
		data to the specified URL, you can set the `data` property in
		the URLRequest object.

		**Note:** If a file being loaded contains non-ASCII characters (as
		found in many non-English languages), it is recommended that you save the
		file with UTF-8 or UTF-16 encoding as opposed to a non-Unicode format like
		ASCII.

		 A SWF file in the local-with-filesystem sandbox may not load data
		from, or provide data to, a resource that is in the network sandbox.

		 By default, the calling SWF file and the URL you load must be in
		exactly the same domain. For example, a SWF file at www.adobe.com can load
		data only from sources that are also at www.adobe.com. To load data from a
		different domain, place a URL policy file on the server hosting the
		data.

		You cannot connect to commonly reserved ports. For a complete list of
		blocked ports, see "Restricting Networking APIs" in the _OpenFL
		Developer's Guide_.

		 In Flash Player 10 and later, if you use a multipart Content-Type (for
		example "multipart/form-data") that contains an upload (indicated by a
		"filename" parameter in a "content-disposition" header within the POST
		body), the POST operation is subject to the security rules applied to
		uploads:

		* The POST operation must be performed in response to a user-initiated
		action, such as a mouse click or key press.
		* If the POST operation is cross-domain (the POST target is not on the
		same server as the SWF file that is sending the POST request), the target
		server must provide a URL policy file that permits cross-domain
		access.

		Also, for any multipart Content-Type, the syntax must be valid
		(according to the RFC2046 standards). If the syntax appears to be invalid,
		the POST operation is subject to the security rules applied to
		uploads.

		For more information related to security, see the Flash Player
		Developer Center Topic: [Security](http://www.adobe.com/go/devnet_security_en).

		@param request A URLRequest object specifying the URL to download.
		@throws ArgumentError `URLRequest.requestHeader` objects may
							  not contain certain prohibited HTTP request headers.
							  For more information, see the URLRequestHeader class
							  description.
		@throws MemoryError   This error can occur for the following reasons: 1)
							  Flash Player or AIR cannot convert the
							  `URLRequest.data` parameter from UTF8 to
							  MBCS. This error is applicable if the URLRequest
							  object passed to `load()` is set to
							  perform a `GET` operation and if
							  `System.useCodePage` is set to
							  `true`. 2) Flash Player or AIR cannot
							  allocate memory for the `POST` data. This
							  error is applicable if the URLRequest object passed
							  to `load` is set to perform a
							  `POST` operation.
		@throws SecurityError Local untrusted files may not communicate with the
							  Internet. This may be worked around by reclassifying
							  this file as local-with-networking or trusted.
		@throws SecurityError You are trying to connect to a commonly reserved
							  port. For a complete list of blocked ports, see
							  "Restricting Networking APIs" in the _OpenFL
							  Developer's Guide_.
		@throws TypeError     The value of the request parameter or the
							  `URLRequest.url` property of the
							  URLRequest object passed are `null`.
		@event complete           Dispatched after data has loaded successfully.
		@event httpResponseStatus Dispatched if a call to the `load()`
								  method attempts to access data over HTTP and
								  Adobe AIR is able to detect and return the
								  status code for the request.
		@event httpStatus         If access is over HTTP, and the current Flash
								  Player environment supports obtaining status
								  codes, you may receive these events in addition
								  to any `complete` or
								  `error` event.
		@event ioError            The load operation could not be completed.
		@event open               Dispatched when a load operation commences.
		@event progress           Dispatched when data is received as the download
								  operation progresses.
		@event securityError      A load operation attempted to retrieve data from
								  a server outside the caller's security sandbox.
								  This may be worked around using a policy file on
								  the server.
		@event securityError      A load operation attempted to load a SWZ file (a
								  Adobe platform component), but the certificate
								  is invalid or the digest does not match the
								  component.

		@see [Loading external data](https://books.openfl.org/openfl-developers-guide/http-communications/loading-external-data.html)
	**/
	public function load(request:URLRequest):Void
	{
		close();
		var generation = ++__loadGeneration;
		__loading = true;
		dispatchEvent(new Event(Event.OPEN));
		if (!__loading || generation != __loadGeneration) return;

		if (request == null)
		{
			__loading = false;
			throw "Null access";
		}

		#if (flight >= "0.6.0" && (hl || cpp) && !lime)
		var prepared = __toFlightRequest(request);
		__nativeRequest = new NativeURLRequest();
		__nativeRequest.start(prepared, function(loaded, total) __onProgress(generation, loaded, total),
			function(response) __complete(generation, request, response));
		#elseif (flight >= "0.6.0" && sys && lime)
		__loadLimeRequest(generation, request);
		#else
		var progress = FlightSignals.createSignal();
		FlightSignals.connectSignal(progress, function(value:NetProgress):Void
		{
			if (value.phase == "download") __onProgress(generation, value.loaded, value.total);
		});

		var flightRequest = __toFlightRequest(request);
		var host = __getNetHost();
		if (host == null) return;

		#if (js && flight_esm)
		__abortController = new AbortController();
		var promise = FlightNet.sendNetRequest(host, flightRequest, {progress: progress, signal: __abortController.signal});
		#else
		var promise = FlightNet.sendNetRequest(host, flightRequest, {progress: progress});
		#end
		promise.then(function(response:NetResponse):NetResponse
		{
			__defer(function():Void __complete(generation, request, response));
			return response;
		}, function(error:Dynamic):NetResponse
		{
			__defer(function():Void __fail(generation, Std.string(error)));
			return cast null;
		});
		#end
	}

	@:noCompletion private function __onProgress(generation:Int, loaded:Float, total:Float):Void
	{
		if (!__loading || generation != __loadGeneration) return;
		bytesLoaded = Std.int(loaded);
		bytesTotal = Std.int(total);
		dispatchEvent(new ProgressEvent(ProgressEvent.PROGRESS, false, false, loaded, total));
	}

	#if (flight >= "0.6.0" && sys && lime)
	@:noCompletion private function __loadLimeRequest(generation:Int, request:URLRequest):Void
	{
		if (request.url == null)
		{
			__complete(generation, request, {body: null, headers: null, status: 0, statusText: "The URI must not be null", ok: false});
			return;
		}

		var http = new HTTPRequest<Bytes>(request.url);
		__httpRequest = http;
		http.method = request.method;
		http.contentType = request.contentType;
		http.followRedirects = request.followRedirects;
		http.timeout = Std.int(request.idleTimeout);
		http.manageCookies = request.manageCookies;
		http.withCredentials = request.withCredentials;
		http.userAgent = request.userAgent;
		http.enableResponseHeaders = true;

		if (request.data != null)
		{
			if (Type.typeof(request.data) == Type.ValueType.TObject)
			{
				for (field in Reflect.fields(request.data))
				{
					http.formData.set(field, Reflect.field(request.data, field));
				}
			}
			else
			{
				http.data = Std.isOfType(request.data, Bytes) ? cast request.data : Bytes.ofString(Std.string(request.data));
			}
		}
		if (request.requestHeaders != null)
		{
			for (header in request.requestHeaders)
			{
				http.headers.push(new HTTPRequestHeader(header.name, header.value));
			}
		}

		var future = http.load();
		future.onProgress(function(loaded, total) __onProgress(generation, loaded, total));
		future.onError(function(error)
		{
			__complete(generation, request, {
				body: http.responseData,
				headers: http.responseHeaders,
				status: http.responseStatus,
				statusText: Std.string(error),
				ok: false
			});
		});
		future.onComplete(function(body)
		{
			__complete(generation, request, {body: body, headers: http.responseHeaders, status: http.responseStatus, statusText: "", ok: true});
		});
	}
	#end

	@:noCompletion private function __complete(generation:Int, request:URLRequest, response:NetResponse):Void
	{
		if (!__loading || generation != __loadGeneration) return;
		#if (js && flight_esm)
		__abortController = null;
		#elseif (flight >= "0.6.0" && (hl || cpp) && !lime)
		__nativeRequest = null;
		#elseif (flight >= "0.6.0" && sys && lime)
		__httpRequest = null;
		#end
		__dispatchStatus(generation, response, request.url);
		if (!__loading || generation != __loadGeneration) return;
		__loading = false;

		data = __decodeResponse(response.body);
		if (!response.ok)
		{
			#if !(hl && lime && flight >= "0.6.0")
			if (Std.int(response.status) == 403)
			{
				dispatchEvent(new SecurityErrorEvent(SecurityErrorEvent.SECURITY_ERROR, false, false, response.statusText));
				return;
			}
			#end
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, response.statusText));
			return;
		}

		dispatchEvent(new Event(Event.COMPLETE));
	}

	@:noCompletion private function __decodeResponse(body:Dynamic):Dynamic
	{
		return switch (dataFormat)
		{
			case URLLoaderDataFormat.BINARY:
				if (body == null)
				{
					new ByteArray();
				}
				else if (Std.isOfType(body, Bytes))
				{
					ByteArray.fromBytes(cast body);
				}
				#if js
				else if (Std.isOfType(body, js.lib.ArrayBuffer))
				{
					ByteArray.fromBytes(Bytes.ofData(cast body));
				}
				#end
				else
				{
					ByteArray.fromBytes(Bytes.ofString(Std.string(body)));
				}

			default:
				var text = body == null ? null : Std.isOfType(body, Bytes) ? (cast body : Bytes).toString() : Std.string(body);
				if (dataFormat == URLLoaderDataFormat.VARIABLES)
				{
					var variables:URLVariables = cast {};
					variables.decode(text == null ? "" : text);
					variables;
				}
				else
				{
					text;
				}
		}
	}

	@:noCompletion private function __dispatchStatus(generation:Int, response:NetResponse, requestURL:String):Void
	{
		var status = Std.int(response.status);
		var responseEvent = new HTTPStatusEvent(HTTPStatusEvent.HTTP_RESPONSE_STATUS, false, false, status);
		#if (flight >= "0.6.0" && (hl || cpp) && !lime)
		responseEvent.responseURL = response.url;
		#else
		responseEvent.responseURL = requestURL;
		#end
		responseEvent.responseHeaders = [];
		if (response.headers != null)
		{
			#if (flight >= "0.6.0" && sys)
			for (header in response.headers)
			{
				responseEvent.responseHeaders.push(new URLRequestHeader(header.name, header.value));
			}
			#else
			for (name in Reflect.fields(response.headers))
			{
				responseEvent.responseHeaders.push(new URLRequestHeader(name, Std.string(Reflect.field(response.headers, name))));
			}
			#end
		}
		dispatchEvent(responseEvent);
		if (__loading && generation == __loadGeneration)
		{
			dispatchEvent(new HTTPStatusEvent(HTTPStatusEvent.HTTP_STATUS, false, false, status));
		}
	}

	#if !(flight >= "0.6.0" && sys && (lime || hl || cpp))
	@:noCompletion private function __fail(generation:Int, message:String):Void
	{
		if (!__loading || generation != __loadGeneration) return;
		__loading = false;
		#if (js && flight_esm)
		__abortController = null;
		#end
		dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, message));
	}

	@:noCompletion private static function __defer(callback:Void->Void):Void
	{
		#if (clay || lime || js)
		callback();
		#else
		haxe.Timer.delay(callback, 0);
		#end
	}

	@:noCompletion private static function __getNetHost():FlightNetHost
	{
		if (__netHost != null || __netHostResolved) return __netHost;

		#if (js && (html5 || flight_esm))
		__netHost = cast FlightHostWeb.webHostNet;
		__netHostResolved = true;
		#elseif (clay && sys)
		__netHost = cast FlightHostClay.createClayHost();
		__netHostResolved = true;
		#elseif (lime && sys)
		if (LimeApplication.current != null)
		{
			__netHost = cast FlightHostLime.createLimeHost(LimeApplication.current);
			__netHostResolved = true;
		}
		#else
		__netHostResolved = true;
		#end

		return __netHost;
	}
	#end

	#if !(flight >= "0.6.0" && sys && lime)
	@:noCompletion private static function __encodeData(value:Dynamic):String
	{
		if (value == null) return "";
		if (Std.isOfType(value, String)) return cast value;
		if (Std.isOfType(value, Bytes)) return (cast value : Bytes).toString();

		var values = [];
		for (name in Reflect.fields(value))
		{
			values.push(StringTools.urlEncode(name) + "=" + StringTools.urlEncode(Std.string(Reflect.field(value, name))));
		}
		return values.length == 0 ? Std.string(value) : values.join("&");
	}

	@:noCompletion private function __toFlightRequest(request:URLRequest):NetRequest
	{
		var method = request.method == null ? URLRequestMethod.GET : request.method;
		var url = request.url;
		var body:Dynamic = null;
		if (request.data != null && url != null)
		{
			if (method == URLRequestMethod.GET)
			{
				var query = __encodeData(request.data);
				if (query != "") url += (url.indexOf("?") == -1 ? "?" : "&") + query;
			}
			else if (Std.isOfType(request.data, Bytes))
			{
				#if (js && flight_esm)
				var bytes:Bytes = cast request.data;
				var data = bytes.getData();
				body = data.byteLength == bytes.length ? data : data.slice(0, bytes.length);
				#elseif (flight >= "0.6.0" && (hl || cpp) && !lime)
				var bytes:Bytes = cast request.data;
				body = bytes.sub(0, bytes.length);
				#else
				body = cast request.data;
				#end
			}
			else
			{
				body = __encodeData(request.data);
			}
		}

		var headers:Dynamic = {};
		if (request.requestHeaders != null)
		{
			for (header in request.requestHeaders)
			{
				if (header != null && header.name != null) Reflect.setField(headers, header.name, header.value);
			}
		}
		if (request.contentType != null) Reflect.setField(headers, "Content-Type", request.contentType);
		if (request.userAgent != null) Reflect.setField(headers, "User-Agent", request.userAgent);

		return cast {
			url: url,
			method: method,
			headers: headers,
			body: body,
			responseType: dataFormat == URLLoaderDataFormat.BINARY ? "arraybuffer" : "text",
			timeoutMs: request.idleTimeout,
			credentials: request.manageCookies || request.withCredentials ? "include" : "omit",
			redirect: request.followRedirects ? "follow" : "manual"
		};
	}
	#end
}
#else
typedef URLLoader = flash.net.URLLoader;
#end
