package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import haxe.io.BytesBuffer;

#if hl
private typedef BytePointer = hl.Bytes;
private typedef ModulePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef ModulePointer = cpp.Star<cpp.Void>;
#end

/**
	Tracker modules (MOD, XM, IT, S3M and the others SDL_sound's ModPlug decoder takes), rendered whole as Lime 8.4.0
	renders them through SDL_sound 2: libmodplug at the commit Lime pins (native/modplug), 16-bit stereo at 44,100 Hz.
**/
@:noCompletion
class NativeModPlug
{
	/** SDL_sound_modplug.c's extensions, which it takes a module by **/
	public static final EXTENSIONS = [
		"669", "AMF", "AMS", "DBM", "DMF", "DSM", "FAR", "GDM", "IT", "MDL", "MED", "MOD", "MT2", "MTM", "OKT", "PTM", "PSM", "S3M",
		"STM", "ULT", "UMX", "XM"
	];

	public static inline var CHANNELS = 2;
	public static inline var SAMPLE_RATE = 44100;

	/**
		The module type Lime 8.4.0 names bytes from, as its SDLSound.cpp GuessExtension does for SDL_sound, which takes a
		module only by an extension; null for anything else
	**/
	public static function guess(bytes:Bytes, length:Int):String
	{
		inline function at(position:Int, text:String):Bool
			return length >= position + text.length && bytes.getString(position, text.length) == text;
		if (at(0, "Extended Module: ")) return "XM";
		if (at(0, "IMPM")) return "IT";
		if (at(44, "SCRM")) return "S3M";
		if (at(0, "MTM")) return "MTM";
		if (at(0, "OKTASONG")) return "OKT";
		if (length >= 4 && at(0, "MMD") && bytes.get(3) >= "0".code && bytes.get(3) <= "3".code) return "MED";
		if (at(0, "MAS_UTrack_V00")) return "ULT";
		if (at(0, "DBM0")) return "DBM";
		if (at(0, "MT20")) return "MT2";
		if (length >= 1084)
		{
			final tag = bytes.getString(1080, 4);
			if (["M.K.", "M!K!", "M&K!", "N.T.", "FLT4", "FLT8", "CD81", "OKTA", "OCTA"].indexOf(tag) > -1) return "MOD";
			final first = bytes.get(1080);
			final second = bytes.get(1081);
			final digits1 = first >= "1".code && first <= "9".code;
			final digits2 = digits1 && second >= "0".code && second <= "9".code;
			if ((digits1 && tag.substr(1) == "CHN") || (digits2 && (tag.substr(2) == "CH" || tag.substr(2) == "CN"))) return "MOD";
		}
		return null;
	}

	/** The module's samples, 16-bit stereo at 44,100 Hz, or null where libmodplug doesn't take it **/
	public static function render(bytes:Bytes):Bytes
	{
		if (bytes == null || bytes.length == 0) return null;
		final data = bytes.getData();
		final module = ModPlugAbi.load(#if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end, bytes.length);
		if (module == null) return null;
		final output = new BytesBuffer();
		// SDL_sound's buffer for Lime, a whole number of frames
		final chunk = Bytes.alloc(16384);
		final chunkData = chunk.getData();
		final pointer = #if hl chunkData.bytes #else cpp.Pointer.arrayElem(chunkData, 0).ptr #end;
		while (true)
		{
			final read = ModPlugAbi.read(module, pointer, chunk.length);
			if (read <= 0) break;
			output.addBytes(chunk, 0, read);
		}
		ModPlugAbi.unload(module);
		return output.getBytes();
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/modplug", "openfl_modplug", null, ["libmodplug"]))
#if cpp
@:include("openfl_modplug.h")
#end
private extern class ModPlugAbi
{
	#if hl @:hlNative("openfl_modplug", "load") #else @:native("openfl_modplug_load") #end
	static function load(bytes:BytePointer, length:Int):ModulePointer;
	#if hl @:hlNative("openfl_modplug", "read") #else @:native("openfl_modplug_read") #end
	static function read(module:ModulePointer, buffer:BytePointer, length:Int):Int;
	#if hl @:hlNative("openfl_modplug", "unload") #else @:native("openfl_modplug_unload") #end
	static function unload(module:ModulePointer):Void;
}
#end
