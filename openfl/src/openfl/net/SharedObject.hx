package openfl.net;

#if !flash
#if (js && flight_esm)
import flight.esm.Preferences as FlightStorage;
import flight.esm.types.preferences_contract.Types.HostPreferencesCapability as FlightStorageHost;
#elseif (flight >= "0.6.0" && (hl || cpp))
import openfl._internal.flight.DesktopPreferences as FlightStorage;
import flight.HostPreferencesCapability as FlightStorageHost;
#else
import flight.Storage as FlightStorage;
import flight.types.HasStorageLocal as FlightStorageHost;
#end
import haxe.io.Bytes;
import haxe.Serializer;
import haxe.Unserializer;
import openfl.errors.Error;
import openfl.events.EventDispatcher;
import openfl.utils.Object;
#if (js && flight_esm)
import flight.esm.HostWeb as FlightHostWeb;
#elseif (js && html5)
import flight.HostWeb as FlightHostWeb;
#elseif (clay && sys && !(flight >= "0.6.0" && (hl || cpp)))
import flight.hostClay.HostClay as FlightHostClay;
#elseif ((!lime_flight && lime) && sys && !(flight >= "0.6.0" && (hl || cpp)))
import flight.hostLime.HostLime as FlightHostLime;
import lime.app.Application as LimeApplication;
#end

/**
	Provides the OpenFL shared-object API, using Flight Storage for local
	persistence on supported platform hosts.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class SharedObject extends EventDispatcher
{
	public static var defaultObjectEncoding:ObjectEncoding = ObjectEncoding.DEFAULT;

	public var client:Dynamic;
	public var data(default, null):Dynamic;
	public var fps(null, default):Float;
	public var objectEncoding:ObjectEncoding;
	public var size(get, never):Int;

	@:noCompletion private static var __sharedObjects:Map<String, SharedObject> = new Map();
	@:noCompletion private static var __memoryValues:Map<String, String> = new Map();
	@:noCompletion private static var __storageHost:FlightStorageHost;
	@:noCompletion private static var __storageHostResolved:Bool;

	@:noCompletion private var __localPath:String;
	@:noCompletion private var __name:String;

	@:noCompletion private function new()
	{
		super();
		client = this;
		data = {};
		fps = 0;
		objectEncoding = defaultObjectEncoding;
	}

	public function clear():Void
	{
		data = {};

		var key = __getStorageKey();
		var host = __getStorageHost();
		if (host != null)
		{
			try
			{
				FlightStorage.removeStorageItem(host, key);
			}
			catch (_) {}
		}
		__memoryValues.remove(key);
	}

	public function close():Void {}

	#if !openfl_strict
	public function connect(myConnection:NetConnection, params:String = null):Void
	{
		// Flight has no remote shared-state synchronization protocol. Its Socket
		// transport cannot reproduce SharedObject connection semantics.
	}
	#end

	public function flush(minDiskSpace:Int = 0):SharedObjectFlushStatus
	{
		if (Reflect.fields(data).length == 0) return SharedObjectFlushStatus.FLUSHED;

		var encodedData = Serializer.run(data);
		var key = __getStorageKey();
		var host = __getStorageHost();
		if (host == null)
		{
			__memoryValues.set(key, encodedData);
			return SharedObjectFlushStatus.FLUSHED;
		}

		try
		{
			#if (flight >= "0.6.0" && (hl || cpp))
			if (FlightStorage.setStorageItem(host, key, encodedData))
			#else
			var result:Any = FlightStorage.setStorageItem(host, key, encodedData);
			if (result != null && Reflect.field(result, "reason") == "ok")
			#end
			{
				__memoryValues.remove(key);
				return SharedObjectFlushStatus.FLUSHED;
			}
		}
		catch (_) {}

		__memoryValues.set(key, encodedData);
		return SharedObjectFlushStatus.PENDING;
	}

	public static function getLocal(name:String, localPath:String = null, secure:Bool = false /* note: unsupported**/):SharedObject
	{
		var illegalValues = [" ", "~", "%", "&", "\\", ";", ":", "\"", "'", ",", "<", ">", "?", "#"];
		var allowed = name != null && name != "";
		if (allowed)
		{
			for (value in illegalValues)
			{
				if (name.indexOf(value) != -1)
				{
					allowed = false;
					break;
				}
			}
		}

		if (!allowed) throw new Error("Error #2134: Cannot create SharedObject.");

		var key = (localPath == null ? "" : localPath) + "/" + name;
		if (!__sharedObjects.exists(key))
		{
			var sharedObject = new SharedObject();
			sharedObject.__localPath = localPath;
			sharedObject.__name = name;
			sharedObject.__load();
			__sharedObjects.set(key, sharedObject);
		}
		return __sharedObjects.get(key);
	}

	#if !openfl_strict
	public static function getRemote(name:String, remotePath:String = null, persistence:Dynamic = false, secure:Bool = false):SharedObject
	{
		// Flight has no remote shared-object synchronization protocol.
		return null;
	}

	public function send(args:Array<Dynamic>):Void
	{
		#if (js && openfljs)
		final supplied:Array<Dynamic> = openfl.utils._internal.JsRestArguments.collect(0);
		__send(supplied.length == 1 && (args is Array) ? args : supplied);
		#else
		__send(args);
		#end
	}

	private function __send(args:Array<Dynamic>):Void
	{
		// Remote SharedObject messaging requires the synchronization protocol
		// that is absent from Flight, so this remains the OpenFL no-op stub.
	}
	#end

	public function setDirty(propertyName:String):Void
	{
		// Local flushes serialize the complete data object. Dirty-field tracking
		// matters only for remote synchronization, which Flight does not expose.
	}

	public function setProperty(propertyName:String, value:Object = null):Void
	{
		if (data != null) Reflect.setField(data, propertyName, value);
	}

	@:noCompletion private function __getStorageKey():String
	{
		return "openfl.shared-object:" + (__localPath == null ? "" : __localPath) + "/" + __name;
	}

	@:noCompletion private function __load():Void
	{
		try
		{
			var key = __getStorageKey();
			var encodedData:String = null;
			var host = __getStorageHost();
			if (host != null)
			{
				#if (flight >= "0.6.0" && (hl || cpp))
				encodedData = FlightStorage.getStorageItem(host, key);
				#else
				var result:Any = FlightStorage.getStorageItem(host, key);
				if (result != null && Reflect.field(result, "reason") == "ok") encodedData = Reflect.field(result, "value");
				#end
			}
			if (encodedData == null) encodedData = __memoryValues.get(key);
			if (encodedData == null || encodedData == "") return;

			var unserializer = new Unserializer(Std.string(encodedData));
			unserializer.setResolver(cast {resolveEnum: Type.resolveEnum, resolveClass: __resolveClass});
			var decoded = unserializer.unserialize();
			if (decoded != null) data = decoded;
		}
		catch (_) {}
	}

	@:noCompletion private static function __getStorageHost():FlightStorageHost
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return #if openfl_flight_native_host lime._internal.flight.DesktopServices.getPreferences() #else null #end;
		#else
		if (__storageHost != null || __storageHostResolved) return __storageHost;

		#if (js && flight_esm)
		__storageHost = FlightHostWeb.webHostStorage;
		__storageHostResolved = true;
		#elseif (js && html5)
		__storageHost = cast FlightHostWeb.webStorageHost;
		__storageHostResolved = true;
		#elseif (clay && sys)
		__storageHost = cast FlightHostClay.createClayHost();
		__storageHostResolved = true;
		#elseif ((!lime_flight && lime) && sys)
		if (LimeApplication.current != null)
		{
			__storageHost = cast FlightHostLime.createLimeHost(LimeApplication.current);
			__storageHostResolved = true;
		}
		#else
		__storageHostResolved = true;
		#end

		return __storageHost;
		#end
	}

	@:noCompletion private static function __resolveClass(name:String):Class<Dynamic>
	{
		if (name == null) return null;
		if (StringTools.startsWith(name, "neash.")) name = StringTools.replace(name, "neash.", "openfl.");
		if (StringTools.startsWith(name, "native.")) name = StringTools.replace(name, "native.", "openfl.");
		if (StringTools.startsWith(name, "flash.")) name = StringTools.replace(name, "flash.", "openfl.");
		if (StringTools.startsWith(name, "openfl._v2.")) name = StringTools.replace(name, "openfl._v2.", "openfl.");
		if (StringTools.startsWith(name, "openfl._legacy.")) name = StringTools.replace(name, "openfl._legacy.", "openfl.");
		return Type.resolveClass(name);
	}

	#if sys
	// FlxSave uses the OpenFL 9.5.2 path to discover and migrate older saves.
	@:noCompletion private static function __getPath(localPath:String, name:String):String
	{
		#if (!lime_flight && lime)
		final root = lime.system.System.applicationStorageDirectory;
		#elseif (lime_flight || openfl_flight_native_host)
		final root = lime._internal.flight.SystemPaths.applicationStorageDirectory(openfl.Lib.application?.meta);
		#else
		return name + ".sol";
		#end
		#if (lime || lime_flight || openfl_flight_native_host)
		name = StringTools.replace(StringTools.replace(name, "//", "/"), "//", "/");
		if (StringTools.startsWith(name, "/")) name = name.substr(1);
		if (StringTools.endsWith(name, "/")) name = name.substr(0, name.length - 1);
		final parts = name.split("/");
		final file = parts.pop();
		return root + "/" + localPath + "/" + [for (part in parts) "#" + part + "/"].join("") + file + ".sol";
		#end
	}

	@:noCompletion private static function __mkdir(directory:String):Void
	{
		sys.FileSystem.createDirectory(directory);
	}
	#end

	@:noCompletion private function get_size():Int
	{
		try
		{
			return Bytes.ofString(Serializer.run(data)).length;
		}
		catch (e)
		{
			return 0;
		}
	}
}
#else
typedef SharedObject = flash.net.SharedObject;
#end
