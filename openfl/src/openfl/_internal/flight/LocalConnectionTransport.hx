package openfl._internal.flight;

import lime._internal.flight.NativeWorkerLoop;
import lime.app.Promise;

import haxe.crypto.Sha256;
import haxe.io.Bytes;
#if js
import js.html.BroadcastChannel;
import js.lib.Promise;
#end

/** Owns a local endpoint and delivers its messages on the caller's event loop. **/
@:noCompletion
class LocalConnectionTransport
{
	public static inline var MAX_PACKET:Int = 65536;
	private final release:Void->Void;
	private var closed = false;

	private function new(release:Void->Void)
	{
		this.release = release;
	}

	public function close():Void
	{
		if (closed) return;
		closed = true;
		release();
	}

	public static function supported():Bool
	{
		#if js
		return js.Syntax.code("typeof BroadcastChannel === 'function' && !!globalThis.navigator?.locks");
		#elseif ((hl || cpp) && (linux || flight_native_platform == "Linux64" || flight_native_platform == "LinuxArm64"))
		return true;
		#else
		return false;
		#end
	}

	public static function domain():String
	{
		#if js
		final hostname:String = js.Syntax.code("globalThis.location?.hostname");
		if (hostname != null && hostname != "") return hostname;
		#end
		return "localhost";
	}

	public static function listen(key:String, receive:String->Void, ?onConflict:Void->Void):LocalConnectionTransport
	{
		#if js
		return listenWeb(channelName(key), receive, onConflict);
		#elseif ((hl || cpp) && (linux || flight_native_platform == "Linux64" || flight_native_platform == "LinuxArm64"))
		final name = Bytes.ofString(Sha256.encode(key));
		final endpoint = DesktopLocalConnectionAbi.open(raw(name), onConflict != null);
		if (endpoint == null) return null;
		final packet = Bytes.alloc(MAX_PACKET);
		final loop = NativeWorkerLoop.current();
		var listener:LocalConnectionTransport = null;
		final poll = loop.repeat(() -> {
			for (_ in 0...64)
			{
				if (listener.closed) break;
				final length = DesktopLocalConnectionAbi.read(endpoint, raw(packet), packet.length);
				if (length == 0) break;
				receive(packet.getString(0, length));
			}
		}, 8);
		listener = new LocalConnectionTransport(() -> {
			loop.cancel(poll);
			DesktopLocalConnectionAbi.close(endpoint);
		});
		return listener;
		#else
		return null;
		#end
	}

	public static function send(key:String, message:String):Bool
	{
		#if js
		final channel = new BroadcastChannel(channelName(key));
		try
		{
			channel.postMessage(message);
		}
		catch (_:Dynamic)
		{
			channel.close();
			return false;
		}
		channel.close();
		return true;
		#elseif ((hl || cpp) && (linux || flight_native_platform == "Linux64" || flight_native_platform == "LinuxArm64"))
		final name = Bytes.ofString(Sha256.encode(key));
		final packet = Bytes.ofString(message);
		return DesktopLocalConnectionAbi.send(raw(name), raw(packet), packet.length);
		#else
		return false;
		#end
	}

	public static function after(milliseconds:Int, callback:Void->Void):Void->Void
	{
		#if ((hl || cpp) && (linux || flight_native_platform == "Linux64" || flight_native_platform == "LinuxArm64"))
		final loop = NativeWorkerLoop.current();
		var event:sys.thread.EventLoop.EventHandler = null;
		event = loop.repeat(() -> {
			loop.cancel(event);
			callback();
		}, milliseconds);
		return () -> loop.cancel(event);
		#else
		final timer = haxe.Timer.delay(callback, milliseconds);
		return timer.stop;
		#end
	}

	#if js
	private static final owners:Map<String, LocalConnectionTransport> = [];
	private static final releasing:Map<String, Promise<Dynamic>> = [];

	private static function channelName(key:String):String return "openfl.local-connection.v1." + Sha256.encode(key);

	private static function listenWeb(name:String, receive:String->Void, ?onConflict:Void->Void):LocalConnectionTransport
	{
		if (onConflict != null && owners.exists(name)) return null;
		final channel = new BroadcastChannel(name);
		if (onConflict == null)
		{
			channel.onmessage = event -> if (Std.isOfType(event.data, String)) receive(event.data);
			return new LocalConnectionTransport(channel.close);
		}

		var unlock:Void->Void = null;
		var ready:Bool->Void = null;
		var request:Promise<Dynamic> = null;
		final accepted = new Promise<Bool>((resolve, _) -> ready = value -> resolve(value));
		final lease = new Promise<Dynamic>((resolve, _) -> unlock = () -> resolve(null));
		final listener = new LocalConnectionTransport(() -> {
			channel.close();
			owners.remove(name);
			ready(false);
			unlock();
			if (request != null) releasing.set(name, request);
		});
		owners.set(name, listener);
		channel.onmessage = event -> {
			if (Std.isOfType(event.data, String))
				accepted.then(value -> {
					if (value && !listener.closed) receive(event.data);
					return null;
				});
		};

		function deny():Void
		{
			if (listener.closed) return;
			listener.close();
			onConflict();
		}

		function acquire():Dynamic
		{
			if (listener.closed) return null;
			final locks:Dynamic = js.Syntax.code("globalThis.navigator.locks");
			return locks.request(name, {ifAvailable: true}, lock -> {
				if (lock == null)
				{
					deny();
					return null;
				}
				ready(true);
				return lease;
			});
		}

		final previous = releasing.get(name);
		request = (previous ?? Promise.resolve(null)).then(_ -> acquire());
		request.then(_ -> {
			if (releasing.get(name) == request) releasing.remove(name);
			return null;
		}, _ -> {
			deny();
			if (releasing.get(name) == request) releasing.remove(name);
			return null;
		});
		return listener;
	}
	#end

	#if ((hl || cpp) && (linux || flight_native_platform == "Linux64" || flight_native_platform == "LinuxArm64"))
	private static inline function raw(bytes:Bytes):LocalBytes
		return #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	#end
}

#if ((hl || cpp) && (linux || flight_native_platform == "Linux64" || flight_native_platform == "LinuxArm64"))
#if hl
private typedef LocalBytes = hl.Bytes;
private typedef LocalEndpoint = hl.Bytes;
#else
private typedef LocalBytes = cpp.Star<cpp.UInt8>;
@:include("flighthost_local_connection.h")
@:native("LocalEndpoint")
private extern class NativeLocalEndpoint {}
private typedef LocalEndpoint = cpp.Star<NativeLocalEndpoint>;
#end

@:build(lime._internal.flight.NativeBindingBuild.link("native/local-connection", "flighthost_local_connection"))
#if cpp
@:include("flighthost_local_connection.h")
#end
private extern class DesktopLocalConnectionAbi
{
	#if hl @:hlNative("flighthost_local_connection", "open") #else @:native("flighthost_local_connection_open") #end
	static function open(name:LocalBytes, ownName:Bool):LocalEndpoint;

	#if hl @:hlNative("flighthost_local_connection", "read") #else @:native("flighthost_local_connection_read") #end
	static function read(endpoint:LocalEndpoint, bytes:LocalBytes, capacity:Int):Int;

	#if hl @:hlNative("flighthost_local_connection", "send") #else @:native("flighthost_local_connection_send") #end
	static function send(name:LocalBytes, bytes:LocalBytes, length:Int):Bool;

	#if hl @:hlNative("flighthost_local_connection", "close") #else @:native("flighthost_local_connection_close") #end
	static function close(endpoint:LocalEndpoint):Void;
}
#end
