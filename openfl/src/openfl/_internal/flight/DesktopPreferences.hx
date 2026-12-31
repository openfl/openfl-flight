package openfl._internal.flight;

#if (flight >= "0.6.0" && (hl || cpp))
import flight.HostPreferencesCapability;
import flight.Preferences.freeStorageRemoveItemResult;
import haxe.Json;
#if hl
import flight._hl.NativeStringFfi;
import flight._hl._fn.Preferences as NativePreferences;
#elseif cpp
import flight._cpp.NativeStringFfi;
import flight._cpp._fn.Preferences as NativePreferences;
#end

/** Native string preferences backed by the Flight desktop service owner. **/
@:noCompletion
class DesktopPreferences
{
	public static function getStorageItem(host:HostPreferencesCapability, key:String):String
	{
		#if hl
		// The native out slot receives one pointer. Zero the upper word for 32-bit builds.
		final slot = new hl.Bytes(8);
		slot.fill(0, 8, 0);
		if (FlightNative.getStorageJson(capability(host), utf8(key), slot, null) != 1) return null;
		final value = hl.Bytes.fromAddress(haxe.Int64.make(slot.getI32(4), slot.getI32(0)));
		#else
		var value:cpp.Star<cpp.Void> = null;
		if (FlightNative.getStorageJson(capability(host), utf8(key), untyped __cpp__("(void **)&{0}", value), null) != 1) return null;
		#end
		if (value == null) return null;
		final raw = FlightNative.getJsonValueText(value);
		FlightNative.freeJsonValue(value);
		if (raw == null) return null;
		#if hl
		final text = @:privateAccess String.fromUTF8(raw);
		#else
		final utf8:cpp.ConstCharStar = cast raw;
		final text = utf8.toString();
		#end
		NativeStringFfi.freeString(raw);
		final decoded = Json.parse(text);
		return decoded is String ? decoded : null;
	}

	public static function setStorageItem(host:HostPreferencesCapability, key:String, value:String):Bool
	{
		final text = Json.stringify(value);
		final json = FlightNative.createJsonValue(utf8(text));
		if (json == null) return false;
		final status = FlightNative.setStorageJson(capability(host), utf8(key), json, null, null);
		FlightNative.freeJsonValue(json);
		return status == 1;
	}

	static inline function capability(host:HostPreferencesCapability):#if hl hl.Bytes #else cpp.Star<cpp.Void> #end
		return cast host;

	// A string as flight-hx's bindings pass it: UTF-8, and null as null
	static inline function utf8(value:String):#if hl hl.Bytes #else cpp.ConstCharStar #end
		return #if hl value == null ? null : @:privateAccess value.toUtf8() #else (cast value : cpp.ConstCharStar) #end;

	public static function removeStorageItem(host:HostPreferencesCapability, key:String):Void
	{
		final result = NativePreferences.removeStorageItem(host, #if hl @:privateAccess key.toUtf8() #else key #end, null);
		if (result != null) freeStorageRemoveItemResult(result);
	}
}
#end
