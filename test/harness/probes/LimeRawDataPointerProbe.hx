import haxe.io.Bytes;
import lime.utils.DataPointer;
import lime.utils.Bytes as LimeBytes;
import lime.system.CFFIPointer;
#if (cpp && lime_harfbuzz)
import lime.text.harfbuzz.HBBlob;
import lime.text.harfbuzz.HBFace;
import lime.text.harfbuzz.HBMemoryMode;
#end

class LimeRawDataPointerProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final bytes = Bytes.ofHex("00234567");
		final fromBytes = DataPointer.fromBytes(bytes);
		final base:Float = fromBytes;
		if (base <= 0 || fromBytes <= 0 || fromBytes + 1 == fromBytes || (fromBytes + 1 : Float) != base + 1)
			throw "The managed pointer lost its native address or offset.";
		if (LimeBytes.__fromNativePointer(fromBytes + 1, 2).toHex() != "2345")
			throw "The managed pointer did not copy from its offset.";
		#if cpp
		final raw:DataPointer = cpp.Pointer.arrayElem(bytes.getData(), 1);
		if (raw != fromBytes + 1 || (raw : Float) != base + 1)
			throw "The hxcpp pointer did not compare equal to the same storage.";
		final library = Sys.args()[0];
		final handle = new CFFIPointer(cpp.Lib.load(library, "make_pointer", 0)());
		final fromExtension:DataPointer = handle;
		if ((fromExtension : Float) != handle.get()
			|| LimeBytes.__fromNativePointer(fromExtension + 1, 2).toHex() != "0305")
			throw "The extension pointer did not preserve its native address.";
		#if lime_harfbuzz
		final borrowed = new HBBlob(raw, 2, HBMemoryMode.READONLY);
		final duplicate = new HBBlob(raw, 2, HBMemoryMode.DUPLICATE);
		final child = borrowed.createSubBlob(1, 1);
		if (borrowed.length != 2 || duplicate.length != 2 || child.length != 1)
			throw "Raw HarfBuzz blob lengths changed.";
		#if lime_flight
		bytes.set(1, 0xAB);
		if (LimeBytes.__fromNativePointer(borrowed.data, 2).toHex() != "ab45"
			|| LimeBytes.__fromNativePointer(duplicate.data, 2).toHex() != "2345")
			throw "Raw HarfBuzz blobs did not preserve their ownership mode.";
		if (LimeBytes.__fromNativePointer(child.data, 1).toHex() != "45")
			throw "A raw sub-blob lost its pointer offset.";
		#else
		if (borrowed.data != 0 || duplicate.data != 0 || child.data != 0)
			throw "The pinned hxcpp HarfBuzz blob getter changed its address behavior.";
		#end
		final contents = sys.io.File.getBytes(Sys.args()[1]);
		final nativeFont:DataPointer = cpp.Pointer.ofArray(contents.getData());
		final face = new HBFace(new HBBlob(nativeFont, contents.length, HBMemoryMode.READONLY), 0);
		if (face.glyphCount <= 0 || face.upem <= 0) throw "A face could not read its raw font storage.";
		Sys.println('Raw font metrics match glyph count ${face.glyphCount} and units per em ${face.upem}');
		#end
		#if lime_flight
		final managed = new CFFIPointer(new lime.system.CFFIPointer.ManagedHandle());
		final opaque:DataPointer = managed;
		if (opaque != 0)
			throw "The managed handle was interpreted as a raw memory address.";
		#end
		#end
		final nil:DataPointer = 0;
		if (nil + 1 != 0)
			throw "A null source changed after arithmetic.";
		Sys.println("PASS Lime native pointer conversions, address equality, offsets and byte copies");
	}
}
