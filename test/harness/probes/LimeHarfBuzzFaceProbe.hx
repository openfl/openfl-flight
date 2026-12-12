import haxe.io.Bytes;
import lime.text.harfbuzz.HBBlob;
import lime.text.harfbuzz.HBFace;
import lime.text.harfbuzz.HBMemoryMode;
import lime.utils.DataPointer;

class LimeHarfBuzzFaceProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if (lime_cffi && lime_harfbuzz)
		final mono = sys.io.File.getBytes(Sys.args()[0]);
		final sans = sys.io.File.getBytes(Sys.args()[1]);
		final singleBlob = blobFrom(mono, 0);
		final single = new HBFace(singleBlob, 82);
		if (!singleBlob.immutable) throw "A face did not make its source blob immutable.";
		check("standalone face", single, 82, 897, 2048);

		final collection = makeCollection(mono, sans);
		final collectionBlob = blobFrom(collection, 8);
		final face = new HBFace(collectionBlob, 1);
		check("collection face", face, 1, 3246, 1000);
		check("named instance index", new HBFace(collectionBlob, 0x10001), 0x10001, 3246, 1000);
		check("missing collection face", new HBFace(collectionBlob, 3), 3, 0, 1000);

		final changed = new HBFace(collectionBlob, 0);
		changed.index = 1;
		check("changed index", changed, 1, 897, 2048);
		changed.glyphCount = 345;
		changed.upem = 1234;
		check("explicit metadata", changed, 1, 345, 1234);
		changed.glyphCount = -1;
		changed.upem = 0;
		check("reset metadata", changed, 1, 897, 2048);

		final empty = HBFace.empty;
		if (!empty.immutable || changed.immutable) throw "Incorrect HarfBuzz face mutability.";
		empty.index = 1;
		empty.glyphCount = 145;
		empty.upem = 10;
		check("immutable empty face", empty, 0, 0, 1000);
		check("face from empty blob", new HBFace(HBBlob.empty, 3), 3, 0, 1000);
		Sys.println("PASS Lime HarfBuzz standalone, collection and empty font faces");
		#else
		final face = new HBFace(HBBlob.empty, 3);
		if (face.index != 0 || face.glyphCount != 0 || face.upem != 0 || face.immutable)
			throw "Incorrect disabled HarfBuzz face metadata.";
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime HarfBuzz face disabled target");
		#end
		#end
	}

	#if (lime_cffi && lime_harfbuzz)
	private static function blobFrom(bytes:Bytes, offset:Int):HBBlob
	{
		final source = DataPointer.fromBytes(bytes) + offset;
		final blob = new HBBlob(source, bytes.length - offset, HBMemoryMode.READONLY);
		#if (cpp && harness_capture)
		// The guarded public data getter drops the address in its CFFIPointer conversion.
		final address:Float = @:privateAccess lime._internal.backend.native.NativeCFFI.lime_hb_blob_get_data(blob);
		if (address != (source : Float)) throw "The guarded face probe could not verify its backing address.";
		#end
		return blob;
	}

	private static function check(label:String, face:HBFace, index:Int, glyphCount:Int, units:Int):Void
	{
		if (face.index != index || face.glyphCount != glyphCount || face.upem != units)
			throw '$label returned index ${face.index}, glyph count ${face.glyphCount} and units per em ${face.upem}.';
	}

	private static function makeCollection(first:Bytes, second:Bytes):Bytes
	{
		final start = 8;
		final firstOffset = 32;
		final secondOffset = (firstOffset + first.length + 3) & ~3;
		final data = Bytes.alloc(start + secondOffset + second.length);
		data.blit(start, Bytes.ofString("ttcf"), 0, 4);
		writeUInt32(data, start + 4, 0x10000);
		writeUInt32(data, start + 8, 2);
		writeUInt32(data, start + 12, firstOffset);
		writeUInt32(data, start + 16, secondOffset);
		writeFace(data, first, start, firstOffset);
		writeFace(data, second, start, secondOffset);
		return data;
	}

	private static function writeFace(destination:Bytes, font:Bytes, start:Int, faceOffset:Int):Void
	{
		destination.blit(start + faceOffset, font, 0, font.length);
		final count = font.get(4) << 8 | font.get(5);
		for (index in 0...count)
		{
			final field = 20 + index * 16;
			final table = (font.get(field) << 24) | (font.get(field + 1) << 16) | (font.get(field + 2) << 8) | font.get(field + 3);
			writeUInt32(destination, start + faceOffset + field, faceOffset + table);
		}
	}

	private static function writeUInt32(destination:Bytes, offset:Int, value:Int):Void
	{
		for (index in 0...4) destination.set(offset + index, (value >>> (24 - index * 8)) & 0xFF);
	}
	#end
}
