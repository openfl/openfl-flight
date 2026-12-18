import openfl.display._internal.BitmapFilterBlur;

/**
	Compares the shared blur kernel with Flash's documented BlurFilter model: `quality` passes of a box
	`blurX` pixels wide (https://airsdk.dev/reference/actionscript/3.0/flash/filters/BlurFilter.html).
	A single opaque pixel is blurred horizontally for blur 2, 4 and 5 at quality 1 to 3.

	Flash's documentation does not give an even box's centering or its rounding. The probe therefore
	asserts what the documentation fixes, the kernel's extent and shape for odd sizes, and reports the
	differences it cannot decide as KNOWN.

	Run: haxe -cp openfl/src -cp test/display-smoke/src --run BlurKernelFlashProbe
**/
@:access(openfl.display._internal.BitmapFilterBlur)
class BlurKernelFlashProbe
{
	static inline var SIZE = 31;
	static inline var CENTER = 15;

	static function main():Void
	{
		final failures = [];
		for (blur in [2, 4, 5])
			for (quality in 1...4)
			{
				final kernel = sharedKernel(blur, quality);
				final flash = boxModel(blur, quality);
				final kernelExtent = extent(kernel, value -> value > 0);
				final flashExtent = extent(flash, value -> value > 0);
				final label = 'blur $blur quality $quality';
				if (blur % 2 == 1)
				{
					// An odd box is centered, so the documented model fixes every tap up to rounding.
					if (kernelExtent != flashExtent) failures.push('$label: extent ${kernelExtent} differs from Flash ${flashExtent}');
					for (index in 0...SIZE)
						if (Math.abs(kernel[index] - flash[index]) > 5)
							failures.push('$label: tap ${index - CENTER} is ${kernel[index]}, Flash ${flash[index]}');
					final lost = 255 - Lambda.fold(kernel, (value, sum) -> value + sum, 0);
					if (lost > 0) Sys.println('KNOWN $label: truncation loses $lost of 255 (Flash rounding undocumented)');
				}
				else
					Sys.println('KNOWN $label: kernel spans ${kernelExtent} pixels, a $blur-pixel box spans ${flashExtent} (even-box centering undocumented)');
			}
		if (failures.length > 0)
		{
			for (failure in failures) Sys.println('FAIL $failure');
			Sys.exit(1);
		}
		Sys.println("PASS shared blur kernel matches Flash's documented box model for odd sizes");
	}

	static function sharedKernel(blur:Int, quality:Int):Array<Int>
	{
		final pixels = [for (index in 0...SIZE) index == CENTER ? 0xFF : 0];
		// The alpha byte only: a one-line image blurred horizontally.
		final radius = Math.round(blur) >> 1;
		for (_ in 0...Std.int(Math.max(1, Math.min(3, quality))))
			BitmapFilterBlur.blurAxis(pixels, 1, SIZE, SIZE, 1, radius, true, false);
		return [for (pixel in pixels) pixel & 0xFF];
	}

	static function boxModel(width:Int, quality:Int):Array<Float>
	{
		var line = [for (index in 0...SIZE) index == CENTER ? 255.0 : 0.0];
		final low = width >> 1;
		final high = width - 1 - low;
		for (_ in 0...quality)
		{
			final current = line;
			line = [
				for (index in 0...SIZE)
				{
					var sum = 0.0;
					for (offset in -low...high + 1)
						sum += current[Std.int(Math.max(0, Math.min(SIZE - 1, index + offset)))];
					sum / width;
				}
			];
		}
		return line;
	}

	static function extent<T>(values:Array<T>, nonzero:T->Bool):Int
	{
		var first = -1;
		var last = -1;
		for (index in 0...values.length)
			if (nonzero(values[index]))
			{
				if (first < 0) first = index;
				last = index;
			}
		return first < 0 ? 0 : last - first + 1;
	}
}
