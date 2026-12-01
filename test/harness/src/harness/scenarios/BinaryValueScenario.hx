package harness.scenarios;

import openfl.Vector;
import openfl.errors.EOFError;
import openfl.utils.AssetManifest;
import openfl.utils.AssetType;
import openfl.utils.ByteArray;
import openfl.utils.CompressionAlgorithm;
import openfl.utils.Endian;
import openfl.utils.IDataInput;
import openfl.utils.IDataOutput;
import openfl.utils.IExternalizable;

class BinaryValueScenario {
	public static function run():Dynamic {
		var bytes = new ByteArray(16);
		var output:IDataOutput = cast bytes;
		var input:IDataInput = cast bytes;
		var record = new BinaryRecord(-1234, 0.1);
		output.endian = "bigEndian";
		record.writeExternal(output);
		var firstBytes = [bytes[0], bytes[1]];
		bytes.position = 0;
		var decoded = new BinaryRecord(0, 0);
		decoded.readExternal(input);
		output.endian = "littleEndian";
		bytes.position = 0;
		output.writeShort(-1234);
		var reversedBytes = [bytes[0], bytes[1]];
		bytes.position = bytes.length - 1;
		var caughtEOF = false;
		try {
			input.readDouble();
		} catch (_:EOFError) {
			caughtEOF = true;
		}

		var source = [16777217.0, 0.1, -0.25];
		var floats = Vector.ofArray(source);
		var copy = floats.copy();
		var sliced = floats.slice(1, 3);
		floats[1] = 0.2;
		var fixed = new Vector<Int>(2, true, [4, 8]);
		fixed[1] = 9;

		var manifest = new AssetManifest();
		manifest.addSound(["sound.ogg", "sound.mp3"]);
		manifest.addBitmapData("image.png", "cover");
		manifest.addFont("font.ttf");
		var assets:Array<Dynamic> = Reflect.field(manifest, "assets");
		var unknownEndian:Endian = "unknown";
		var unknownCompression:CompressionAlgorithm = "unknown";
		var raw:CompressionAlgorithm = "deflate";
		var zlib:CompressionAlgorithm = "zlib";
		var lzma:CompressionAlgorithm = "lzma";
		var endianName:String = input.endian;

		return {
			bytes: {
				bigEndian: firstBytes,
				littleEndian: reversedBytes,
				endianName: endianName,
				signedRoundTrip: decoded.count == -1234,
				exactDouble: decoded.ratio == 0.1,
				caughtEOF: caughtEOF,
				positionAfterEOF: bytes.position
			},
			enumValues: {
				unknownEndianIsNull: (unknownEndian : String) == null,
				unknownCompressionIsNull: (unknownCompression : String) == null,
				compressionNames: [(raw : String), (zlib : String), (lzma : String)],
				compressionConstants: raw == DEFLATE && zlib == ZLIB && lzma == LZMA
			},
			vectors: {
				originalPrecision: copy[0] == 16777217 && copy[1] == 0.1,
				sliceIndependent: sliced[0] == 0.1 && sliced[1] == -0.25,
				fixed: fixed.fixed,
				fixedValues: [for (value in fixed) value]
			},
			manifest: {
				ids: [for (asset in assets) asset.id],
				soundPaths: assets[0].pathGroup,
				typesMatch: assets[0].type == AssetType.SOUND && assets[1].type == AssetType.IMAGE && assets[2].type == AssetType.FONT
			}
		};
	}
}

private class BinaryRecord implements IExternalizable {
	public var count:Int;
	public var ratio:Float;

	public function new(count:Int, ratio:Float) {
		this.count = count;
		this.ratio = ratio;
	}

	public function readExternal(input:IDataInput):Void {
		count = input.readShort();
		ratio = input.readDouble();
	}

	public function writeExternal(output:IDataOutput):Void {
		output.writeShort(count);
		output.writeDouble(ratio);
	}
}
