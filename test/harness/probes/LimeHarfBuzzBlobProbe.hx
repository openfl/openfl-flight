import haxe.io.Bytes;
import lime.text.harfbuzz.HBBlob;
import lime.text.harfbuzz.HBLanguage;
import lime.text.harfbuzz.HBMemoryMode;
import lime.utils.DataPointer;

class LimeHarfBuzzBlobProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final bytes = Bytes.ofString("abcdef");
		final pointer = DataPointer.fromBytes(bytes);
		final blob = new HBBlob(pointer, bytes.length, HBMemoryMode.READONLY);
		final language:HBLanguage = "EN_us.UTF-8";
		#if (lime_cffi && lime_harfbuzz)
		if (language.toString() != "en-us" || new HBLanguage("zh_Hant-TW").toString() != "zh-hant-tw"
			|| new HBLanguage("pt+BR").toString() != "pt" || new HBLanguage("!").toString() != ""
			|| new HBLanguage("").toString() != null || new HBLanguage().toString() != "c")
			throw "Incorrect HarfBuzz language normalization.";
		#if (cpp && harness_capture)
		// The stock hxcpp getters convert the returned address through CFFIPointer and yield zero.
		final publicDataIsZero = true;
		#else
		final publicDataIsZero = false;
		#end
		if (blob.length != 6 || blob.immutable || (blob.data == 0) != publicDataIsZero || blob.dataWritable != blob.data)
			throw "Unexpected readonly blob.";
		final child = blob.createSubBlob(2, 10);
		if (child.length != 4 || (child.data == 0) != publicDataIsZero || !blob.immutable || child.immutable || child.dataWritable != child.data)
			throw "Unexpected sub-blob range or mutability.";
		child.makeImmutable();
		if (!child.immutable || child.dataWritable != child.data) throw "Unexpected immutable blob access.";
		final empty = HBBlob.empty;
		if (empty.length != 0 || empty.data != 0 || empty.dataWritable != 0 || !empty.immutable)
			throw "Incorrect empty blob.";
		final invalid = blob.createSubBlob(6, 1);
		if (invalid.length != 0 || invalid.data != 0 || !invalid.immutable) throw "The sub-blob should be empty.";
		#if (hl && harness_capture)
		// The guarded HashLink constructor interprets the incoming double's bits as an address.
		if (blob.data == pointer) throw "The guarded HashLink pointer representation changed.";
		#elseif !harness_capture
		if (blob.data != pointer || child.data != pointer + 2) throw "Blob views should preserve their backing data offsets.";
		final duplicate = new HBBlob(pointer, bytes.length, HBMemoryMode.DUPLICATE);
		if (duplicate.immutable || duplicate.length != 6 || duplicate.data == pointer || duplicate.data != duplicate.dataWritable)
			throw "Duplicate mode did not create its own backing data.";
		final writable = new HBBlob(pointer + 1, 4, HBMemoryMode.WRITABLE);
		if (writable.length != 4 || writable.dataWritable != pointer + 1)
			throw "Writable mode did not preserve its backing data offset.";
		bytes.set(2, "z".code);
		if (child.data.bytes.get(child.data.offset) != "z".code || duplicate.data.bytes.get(2) != "c".code)
			throw "Sub-blob sharing or duplicate ownership was lost.";
		#end
		#else
		if (blob.length != 0 || blob.immutable || ((blob.data : Int) != 0) || ((blob.dataWritable : Int) != 0)
			|| ((DataPointer.fromFile("unused-disabled-path") : Int) != 0) || language.toString() != null)
			throw "Unexpected disabled HarfBuzz blob.";
		#end
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime HarfBuzz blob metadata and language tags");
		#end
	}
}
