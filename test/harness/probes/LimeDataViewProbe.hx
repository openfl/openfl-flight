import lime.utils.ArrayBuffer;
import lime.utils.DataView;

class LimeDataViewProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final buffer = new ArrayBuffer(24);
		#if js
		final bytes = new js.lib.Uint8Array(buffer);
		final byteAt = (offset:Int) -> bytes[offset];
		#else
		final byteAt = buffer.get;
		#end
		final view = new DataView(buffer, 4, 16);
		final start = #if js 4 #else 0 #end;
		if (view.byteOffset != 4 || view.byteLength != 16 || new DataView(buffer, 4).byteLength != 20)
			throw "Incorrect DataView range.";

		view.setInt8(0, -5);
		view.setUint8(1, 0xFA);
		if (view.getInt8(0) != -5 || view.getUint8(0) != 0xFB || byteAt(start) != 0xFB || byteAt(start + 1) != 0xFA)
			throw "Incorrect byte value or write location.";

		view.setInt16(0, -2);
		view.setUint16(2, 0xFEDC, false);
		if (view.getInt16(0) != -2 || byteAt(start) != 0xFE || byteAt(start + 1) != 0xFF || view.getUint16(2, false) != 0xFEDC
			|| byteAt(start + 2) != 0xFE || byteAt(start + 3) != 0xDC)
			throw "Incorrect 16-bit endianness.";

		view.setInt32(0, -1234567, false);
		view.setUint32(4, 0x11223344);
		if (view.getInt32(0, false) != -1234567 || view.getUint32(4) != 0x11223344 || byteAt(start) != 0xFF || byteAt(start + 4) != 0x44)
			throw "Incorrect 32-bit endianness.";

		view.setFloat32(0, -4.5, false);
		view.setFloat64(4, 2.5);
		final floatHighByte = #if js start #else 3 #end;
		if (view.getFloat32(0, false) != -4.5 || view.getFloat64(4) != 2.5 || byteAt(floatHighByte) != 0xC0 || byteAt(start + 11) != 0x40)
			throw "Incorrect floating-point values.";

		assertRangeError(() -> new DataView(buffer, -1).byteLength);
		assertRangeError(() -> new DataView(buffer, 16, 9).byteLength);

		#if js
		assertRangeError(() -> view.getInt32(13));
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		view.setInt8(23, -5);
		if (byteAt(23) != 0xFB) throw "The native view did not address the underlying buffer.";
		Sys.println("PASS Lime DataView range, primitive operations and endianness");
		#end
	}

	static function assertRangeError(action:Void->Int):Void
	{
		final value = try action() catch (_:Dynamic) return;
		throw 'An invalid DataView range returned $value.';
	}
}
