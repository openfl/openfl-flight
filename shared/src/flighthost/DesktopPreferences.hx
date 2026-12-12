package flighthost;

#if (flight >= "0.6.0" && (hl || cpp))
import flight.HostPreferencesCapability;
import flight.Preferences.freeStorageRemoveItemResult;
import haxe.Json;
#if hl
import flight._hl.NativeStringFfi;
import flight._hl._fn.Preferences as NativePreferences;
import flight._hl.raw.RawC0;
import flight._hl.raw.RawF;
import flight._hl.raw.RawG1 as JsonApi;
import flight._hl.raw.RawG2 as ReadApi;
import flight._hl.raw.RawS1 as WriteApi;
#elseif cpp
import flight._cpp.NativeStringFfi;
import flight._cpp._fn.Preferences as NativePreferences;
import flight._cpp.raw.RawC0;
import flight._cpp.raw.RawF;
import flight._cpp.raw.RawG0 as JsonApi;
import flight._cpp.raw.RawG1 as ReadApi;
import flight._cpp.raw.RawS as WriteApi;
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
		if (ReadApi.getStorageJson(cast host, @:privateAccess key.toUtf8(), slot, null) != 1) return null;
		final value = hl.Bytes.fromAddress(haxe.Int64.make(slot.getI32(4), slot.getI32(0)));
		#else
		var value:cpp.Star<cpp.Void> = null;
		if (ReadApi.getStorageJson(cast host, key, untyped __cpp__("&{0}", value), null) != 1) return null;
		#end
		if (value == null) return null;
		final raw = JsonApi.getJsonValueText(value);
		RawF.freeJsonValue(value);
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
		final json = RawC0.createJsonValue(#if hl @:privateAccess text.toUtf8() #else text #end);
		if (json == null) return false;
		final status = WriteApi.setStorageJson(cast host, #if hl @:privateAccess key.toUtf8() #else key #end, json, null, null);
		RawF.freeJsonValue(json);
		return status == 1;
	}

	public static function removeStorageItem(host:HostPreferencesCapability, key:String):Void
	{
		final result = NativePreferences.removeStorageItem(host, #if hl @:privateAccess key.toUtf8() #else key #end, null);
		if (result != null) freeStorageRemoveItemResult(result);
	}
}
#end
