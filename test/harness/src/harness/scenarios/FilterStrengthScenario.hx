package harness.scenarios;

import openfl.display.BitmapData;
import openfl.filters.BitmapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.Point;

/**
	Flash's rule for GlowFilter and DropShadowFilter strength, at the pixel level: the blurred alpha is
	multiplied by strength and clamped to 1. The scenario applies each filter at strengths 1, 2 and 0.5 to the
	same opaque square and reports whether every pixel outside the square follows the rule against strength 1,
	within one step of rounding. Only the rule's outcome is reported, so the result does not depend on the blur
	kernel, which differs between Flash, OpenFL and Flight.
**/
class FilterStrengthScenario {
	public static function run():Dynamic {
		return {
			glow: check(strength -> new GlowFilter(0xFF0000, 1, 4, 4, strength, 1)),
			dropShadow: check(strength -> new DropShadowFilter(0, 0, 0x000000, 1, 4, 4, strength, 1))
		};
	}

	private static function check(create:Float->BitmapFilter):Dynamic {
		final base = alphas(create(1));
		final doubled = alphas(create(2));
		final halved = alphas(create(0.5));
		var partial = 0;
		for (alpha in base) if (alpha > 0 && alpha < 255) partial++;
		return {
			// The blur leaves partly transparent pixels around the square, so the rule is not checked vacuously
			blurred: partial >= 4,
			doubled: follows(base, doubled, 2),
			halved: follows(base, halved, 0.5)
		};
	}

	private static function follows(base:Array<Int>, scaled:Array<Int>, strength:Float):Bool {
		for (i in 0...base.length) {
			final expected = Math.min(255, base[i] * strength);
			if (Math.abs(scaled[i] - expected) > 1) return false;
		}
		return true;
	}

	// The alpha of each pixel outside the square, after the filter
	private static function alphas(filter:BitmapFilter):Array<Int> {
		final size = 12;
		final source = new BitmapData(size, size, true, 0);
		for (y in 5...7) for (x in 5...7) source.setPixel32(x, y, 0xFF336699);
		final result = new BitmapData(size, size, true, 0);
		result.applyFilter(source, source.rect, new Point(), filter);
		final values = [];
		for (y in 0...size) for (x in 0...size) {
			if ((source.getPixel32(x, y) >>> 24) != 0) continue;
			values.push(result.getPixel32(x, y) >>> 24);
		}
		return values;
	}
}
