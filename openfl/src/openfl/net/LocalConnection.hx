package openfl.net;

#if !flash
import openfl._internal.flight.LocalConnectionTransport;
import haxe.Json;
import haxe.crypto.Base64;
import haxe.crypto.Sha256;
import haxe.io.Bytes;
import openfl.errors.ArgumentError;
import openfl.errors.IllegalOperationError;
import openfl.errors.TypeError;
import openfl.events.AsyncErrorEvent;
import openfl.events.EventDispatcher;
import openfl.events.SecurityErrorEvent;
import openfl.events.StatusEvent;
import openfl.utils.ByteArray;

/** Sends method calls to another local application or browser context. **/
class LocalConnection extends EventDispatcher
{
	private static inline var MAX_MESSAGE:Int = 40 * 1024;
	private static inline var REPLY_TIMEOUT:Int = 2000;
	public static var isSupported(get, never):Bool;
	public var client(get, set):Dynamic;
	public var domain(get, never):String;
	public var isPerUser:Bool = false;

	private var endpoint:LocalConnectionTransport;
	private var receiver:Dynamic;
	private final allowed:Map<String, Bool> = [];

	public function new()
	{
		super();
		receiver = this;
	}

	public function allowDomain(domains:haxe.Rest<Dynamic>):Void
	{
		final names:Array<String> = [];
		for (domain in domains)
		{
			if (!Std.isOfType(domain, String)) throw new ArgumentError("Expected a domain name.");
			names.push(cast domain);
		}
		for (name in names) allowed.set(name.toLowerCase(), true);
	}

	public function allowInsecureDomain(domains:haxe.Rest<Dynamic>):Void
	{
		allowDomain(...domains);
	}

	public function connect(connectionName:String):Void
	{
		if (connectionName == null) throw new TypeError("Expected a connection name.");
		if (connectionName == "" || connectionName.indexOf(":") >= 0 || endpoint != null)
			throw new ArgumentError("Invalid connection name or already connected.");
		if (!isSupported) throw new IllegalOperationError("This target does not provide LocalConnection.");

		var candidate:LocalConnectionTransport = null;
		candidate = LocalConnectionTransport.listen(connectionKey(connectionName), receive, () -> {
			if (endpoint != candidate) return;
			endpoint = null;
			final error = new ArgumentError("The connection name is already in use.");
			dispatchEvent(new AsyncErrorEvent(AsyncErrorEvent.ASYNC_ERROR, false, false, error.message, error));
		});
		if (candidate == null) throw new ArgumentError("The connection name is already in use or unavailable.");
		endpoint = candidate;
	}

	public function close():Void
	{
		if (endpoint == null) throw new ArgumentError("The local connection is closed.");
		endpoint.close();
		endpoint = null;
	}

	public function send(connectionName:String, methodName:String, arguments:haxe.Rest<Dynamic>):Void
	{
		if (connectionName == null || methodName == null) throw new TypeError("Expected a connection name and method name.");
		if (connectionName == "" || !validMethod(methodName)) throw new ArgumentError("Invalid connection name or method name.");
		if (!isSupported) throw new IllegalOperationError("This target does not provide LocalConnection.");

		final payload = new ByteArray();
		payload.objectEncoding = ObjectEncoding.AMF3;
		payload.writeObject(arguments.toArray());
		if (payload.length + Bytes.ofString(methodName).length > MAX_MESSAGE)
			throw new ArgumentError("LocalConnection messages are limited to 40 KB.");
		final reply = Sha256.encode(Std.string(haxe.Timer.stamp()) + Std.string(Math.random()));
		final packet = Json.stringify({method: methodName, sender: domain, reply: reply, payload: Base64.encode(payload)});
		if (Bytes.ofString(packet).length > LocalConnectionTransport.MAX_PACKET)
			throw new ArgumentError("LocalConnection packet is too large.");

		var response:LocalConnectionTransport = null;
		var stopTimer:Void->Void = null;
		function complete(status:String):Void
		{
			if (response == null) return;
			response.close();
			response = null;
			stopTimer();
			if (status == "security")
				dispatchEvent(new SecurityErrorEvent(SecurityErrorEvent.SECURITY_ERROR, false, false, "The local receiver refused this domain."));
			dispatchEvent(new StatusEvent(StatusEvent.STATUS, false, false, "", status == "status" ? "status" : "error"));
		}
		response = LocalConnectionTransport.listen("reply:" + reply, complete);
		if (response == null)
		{
			LocalConnectionTransport.after(0, () -> dispatchEvent(new StatusEvent(StatusEvent.STATUS, false, false, "", "error")));
			return;
		}
		final sent = LocalConnectionTransport.send(connectionKey(connectionName), packet);
		stopTimer = LocalConnectionTransport.after(sent ? REPLY_TIMEOUT : 0, () -> complete("error"));
	}

	private function receive(raw:String):Void
	{
		if (raw.length > LocalConnectionTransport.MAX_PACKET) return;
		var packet:LocalConnectionPacket;
		try
		{
			packet = Json.parse(raw);
			if (!Std.isOfType(packet.sender, String) || !Std.isOfType(packet.method, String) || !Std.isOfType(packet.payload, String)
				|| !Std.isOfType(packet.reply, String) || !~/^[0-9a-f]{64}$/.match(packet.reply) || !validMethod(packet.method)) return;
		}
		catch (_:Dynamic) return;

		final reply = "reply:" + packet.reply;
		if (packet.sender != domain && !allowed.exists(packet.sender) && !(packet.sender != "localhost" && allowed.exists("*")))
		{
			LocalConnectionTransport.send(reply, "security");
			return;
		}
		try
		{
			final bytes = Base64.decode(packet.payload);
			if (bytes.length + Bytes.ofString(packet.method).length > MAX_MESSAGE) throw new ArgumentError("LocalConnection message is too large.");
			final input = ByteArray.fromBytes(bytes);
			input.objectEncoding = ObjectEncoding.AMF3;
			final arguments:Dynamic = input.readObject();
			final method = Reflect.field(receiver, packet.method);
			if (!Std.isOfType(arguments, Array) || !Reflect.isFunction(method)) throw new TypeError("The local client method is unavailable.");
			Reflect.callMethod(receiver, method, arguments);
			LocalConnectionTransport.send(reply, "status");
		}
		catch (error:Dynamic)
		{
			LocalConnectionTransport.send(reply, "error");
			dispatchEvent(new AsyncErrorEvent(AsyncErrorEvent.ASYNC_ERROR, false, false, Std.string(error), error));
		}
	}

	private function connectionKey(name:String):String
	{
		if (name.charAt(0) == "_" || name.indexOf(":") >= 0) return "connection:" + name;
		return "connection:" + domain + ":" + name;
	}

	private static function validMethod(name:String):Bool
	{
		return switch (name)
		{
			case "", "allowDomain", "allowInsecureDomain", "client", "domain", "connect", "close", "send", "constructor", "__proto__": false;
			default: true;
		}
	}

	private static inline function get_isSupported():Bool return LocalConnectionTransport.supported();
	private inline function get_domain():String return LocalConnectionTransport.domain();
	private inline function get_client():Dynamic return receiver;

	private function set_client(value:Dynamic):Dynamic
	{
		if (value == null) throw new TypeError("Expected a local connection client.");
		return receiver = value;
	}
}

private typedef LocalConnectionPacket =
{
	final method:String;
	final sender:String;
	final reply:String;
	final payload:String;
}
#else
typedef LocalConnection = flash.net.LocalConnection;
#end
