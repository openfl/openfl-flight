import lime.graphics.PixelFormat;
import lime.math.ARGB;
import lime.math.BGRA;
import lime.math.ColorMatrix;
import lime.math.Matrix3;
import lime.math.RGBA;
import lime.math.Vector2;
import lime.math.Vector4;
import lime.utils.Float32Array;
import lime.utils.UInt8Array;

class LimeMathSmoke
{
	static function main():Void
	{
		checkPackedColors();
		checkMatrices();
		checkVectors();
		trace("PASS Lime packed colors, matrices, and vectors");
	}

	static function checkPackedColors():Void
	{
		final pixels = new UInt8Array(8);
		var color = RGBA.create(128, 64, 32, 128);
		final argb:ARGB = color;
		final bgra:BGRA = color;
		require(argb.a == 128 && argb.r == 128 && argb.g == 64 && argb.b == 32, "ARGB channel conversion");
		require(bgra.b == 32 && bgra.g == 64 && bgra.r == 128 && bgra.a == 128, "BGRA channel conversion");

		color.writeUInt8(pixels, 2, PixelFormat.BGRA32, true);
		require(pixels[1] == 0 && pixels[2] == 16 && pixels[3] == 32 && pixels[4] == 64 && pixels[5] == 128 && pixels[6] == 0,
			"premultiplied BGRA write with byte offset");
		require(color.r == 64 && color.g == 32 && color.b == 16, "premultiplied write mutates the color");

		color.readUInt8(pixels, 2, PixelFormat.BGRA32, true);
		var roundedDown = ARGB.create(128, 64, 32, 16);
		roundedDown.unmultiplyAlpha();
		require(color.r == 128 && color.g == 64 && color.b == 32, "RGBA alpha division rounds");
		require(roundedDown.r == 127 && roundedDown.g == 63 && roundedDown.b == 31, "ARGB alpha division floors");
	}

	static function checkMatrices():Void
	{
		final matrix = new Matrix3(1, 0, 0, 1, 3, 5);
		final view:Float32Array = matrix;
		matrix.concat(new Matrix3(2, 0, 0, 4, 11, 13));
		require(view[0] == 2 && view[4] == 4 && view[6] == 17 && view[7] == 33, "column-major matrix concatenation");
		view[6] = -14;
		require(matrix.tx == -14, "matrix and typed array share storage");
		final inverse:Float32Array = new Matrix3(1, 2, 2, 4, 7, 8).invert();
		require(inverse[0] == 0 && inverse[4] == 0 && inverse[6] == -7 && inverse[7] == -8, "singular matrix inversion");

		final color = new ColorMatrix();
		final colorView:Float32Array = color;
		colorView[19] = 0.5;
		final alpha = color.getAlphaTable();
		require(color.alphaOffset == 127.5 && alpha[0] == 0 && alpha[1] == 128 && alpha[255] == 255, "color matrix alpha table");
		final clone = color.clone();
		color.alphaOffset = 0;
		require(clone.alphaOffset == 127.5 && color.getAlphaTable() == alpha && alpha[1] == 1, "cloned matrix and reused alpha table");
	}

	static function checkVectors():Void
	{
		final point = new Vector2(2, 3);
		final output = new Vector2();
		require(new Matrix3(2, 0, 0, 4, 11, 13).transformVector(point, output) == output && output.x == 15 && output.y == 25,
			"matrix transform writes to supplied vector");
		final cross = new Vector4();
		require(new Vector4(1, 0, 0, 7).crossProduct(new Vector4(0, 1, 0, 8), cross) == cross, "cross product returns supplied vector");
		require(cross.x == 0 && cross.y == 0 && cross.z == 1 && cross.w == 1, "cross product components");
	}

	static function require(condition:Bool, description:String):Void
	{
		if (!condition) throw description;
	}
}
