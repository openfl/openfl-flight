import haxe.io.Bytes;
import lime.utils.BytePointer;
import lime.utils.DataPointer;
import lime.utils.UInt8Array;

class LimeDataPointerProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final bytes = Bytes.ofString("abcdef");
		final wrapped = lime.utils.Bytes.fromBytes(bytes);
		final loaded = lime.utils.Bytes.loadFromBytes(bytes);
		bytes.set(0, "A".code);
		if (wrapped.toString() != "Abcdef" || !loaded.isComplete || loaded.value.toString() != "Abcdef")
			throw "Lime Bytes did not retain the Haxe byte storage.";
		if (lime.utils.Bytes.fromBytes(null) != null || lime.utils.Bytes.loadFromBytes(null).value != null)
			throw "Null Haxe bytes did not produce null Lime bytes.";

		final bytePointer = new BytePointer(bytes, 1);
		final snapshot = DataPointer.fromBytesPointer(bytePointer);
		final base = DataPointer.fromBytes(bytes);
		final view = new UInt8Array(6).subarray(1, 4);
		final buffer = DataPointer.fromArrayBuffer(view.buffer);
		final viewPointer = DataPointer.fromArrayBufferView(view);
		final zero:DataPointer = 0;
		final offset:DataPointer = 3;
		#if (hl || cpp)
		if (snapshot != base + 1 || viewPointer != buffer + 1 || DataPointer.fromBytesData(bytes.getData()) != base)
			throw "A native conversion lost the buffer or byte offset.";
		bytePointer.set(Bytes.ofString("uvwxyz"), null, null, 4);
		if (snapshot != base + 1) throw "Changing a BytePointer also changed a converted DataPointer.";
		if ((zero + 5) != 0 || (zero - 5) != 0 || ((null : DataPointer) + 5) != 0)
			throw "Arithmetic changed a null address.";
		#else
		if (base != 0 || viewPointer != 0 || buffer != 0 || snapshot != 0)
			throw "The disabled native conversions returned a nonzero address.";
		#end
		if (DataPointer.fromBytesPointer(new BytePointer(null, 19)) != 0 || (offset + 5) != 8 || (offset - 2) != 1)
			throw "Null backing and numeric offsets were not distinguished.";
		#if (js && html5)
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime DataPointer snapshots, zero addresses and byte storage");
		#end
	}
}
