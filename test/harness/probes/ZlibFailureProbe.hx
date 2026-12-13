import haxe.Json;
import haxe.io.Bytes;
import harness.JsonAssert;
import openfl.errors.IOError;
import openfl.utils.ByteArray;

class ZlibFailureProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#else
		final cases = Json.parse(haxe.Resource.getString("zlib-failure-observations")).cases;
		final target = #if js "browser" #elseif hl "hl" #else "cpp" #end;
		#end
		for (example in [
			{name: "checksum", hex: "789c4bcbcf070002820146"},
			{name: "truncated", hex: "789c4bcbcf07000282"},
			{name: "garbage", hex: "6e6f7065"},
			{name: "empty", hex: ""},
			{name: "padded", hex: "789c4bcbcf070002820145000000"}
		])
		{
			final packed = ByteArray.fromBytes(Bytes.ofHex(example.hex));
			final initial = packed.length == 0 ? 0 : 2;
			packed.position = initial;
			var byteError:Dynamic = null;
			try packed.uncompress() catch (error:Dynamic) byteError = describe(error);
			final position = packed.position;
			final length = packed.length;
			packed.position = 0;
			final bytes = Bytes.alloc(length);
			for (i in 0...length) bytes.set(i, packed.readUnsignedByte());
			packed.position = position;
			final byteArrayResult = {thrown: byteError, position: position, length: length, hex: bytes.toHex()};

			final input:lime.utils.Bytes = Bytes.ofHex(example.hex);
			var result:lime.utils.Bytes = null;
			var limeError:Dynamic = null;
			try result = input.decompress(lime.utils.CompressionAlgorithm.ZLIB) catch (error:Dynamic) limeError = describe(error);
			final limeResult = {thrown: limeError, result: result?.toHex()};
			#if harness_capture
			trace("ZLIB_BYTEARRAY " + Json.stringify({caseName: example.name, thrown: byteError, position: position,
				length: length, hex: bytes.toHex()}));
			trace("ZLIB_LIME " + Json.stringify({caseName: example.name, thrown: limeError, result: result?.toHex(),
				inputLength: input.length, inputHex: input.toHex()}));
			#else
			final expected = Reflect.field(cases, example.name);
			JsonAssert.equals(expected.input, example.hex, example.name + " input");
			JsonAssert.equals(expected.flashByteArray, byteArrayResult, example.name + " ByteArray");
			JsonAssert.equals(Reflect.field(expected.stockLime, target), limeResult, example.name + " Lime Bytes");
			JsonAssert.equals(expected.input, input.toHex(), example.name + " Lime input");
			#end
		}
		trace("PASS ZlibFailureProbe");
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#end
	}

	static function describe(error:Dynamic):Dynamic
	{
		if (Std.isOfType(error, String)) return {type: "String", message: error, errorID: null};
		if (error == null) return {type: "null", message: null, errorID: null};
		if (Std.isOfType(error, IOError))
		{
			final io:IOError = error;
			return {type: "openfl.errors.IOError", message: io.message, errorID: io.errorID};
		}
		final kind = Type.getClass(error);
		final name = Std.string(Reflect.field(error, "name"));
		return {type: kind == null ? name : Type.getClassName(kind), message: Reflect.field(error, "message"), errorID: Reflect.field(error, "errorID")};
	}

}
