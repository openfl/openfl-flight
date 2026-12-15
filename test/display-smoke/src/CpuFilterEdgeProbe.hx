import openfl.display.BitmapData;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BitmapFilterType;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class CpuFilterEdgeProbe
{
	static function main():Void
	{
		#if js
		try run() catch (error:Dynamic)
		{
			log("ERROR " + Std.string(error));
			throw error;
		}
		#else
		run();
		#end
	}

	static function run():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if !js
		// The seeded and blur-boundary hashes are guarded native OpenFL 9.5.2 captures.
		checkSeededFilters();
		checkBlurBoundaries();
		#end
		checkFilterModes();
		log("PASS CPU filter edges");
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#end
	}

	static function checkSeededFilters():Void
	{
		final seed = new BitmapData(9, 8, true, 0);
		seed.fillRect(new Rectangle(0, 1, 3, 3), 0xFF786048);
		seed.fillRect(new Rectangle(2, 2, 3, 3), 0x8060A0E0);
		if (seed.getPixel32(2, 2) != 0x80609FE1) throw "Native fillRect did not preserve the reference alpha rounding.";
		seed.setPixel32(0, 4, 0x40FF4010);
		seed.setPixel32(6, 5, 0xFFBBCCDD);
		final crop = new Rectangle(0, 1, 5, 4);
		final offset = new Point(-1, 2);
		// The source is the seed itself, so stock's destination sampling and Flash's source sampling read the same
		// pixels. `flash` cases keep their guarded stock hash but follow Flash's mode composition instead.
		final cases:Array<{name:String, filter:BitmapFilter, sha256:String, ?flash:Bool}> = [
			{name: "blur", filter: new BlurFilter(2, 2, 1),
				sha256: "480e2de1f34681e7cd171a647ac7b7d889d905da410fb314d06ef865b0a53a43"},
			{name: "bevel-inner", filter: new BevelFilter(1, 45, 0xFFFFFF, 1, 0, 1, 2, 2, 1, 1, BitmapFilterType.INNER),
				sha256: "50de70a63e55ef88dd5adc90fc313b7d90872e578532852a2d8d196f54576cfc", flash: true},
			{name: "glow-inner", filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1, true),
				sha256: "a1b572f225b2557049c93a829d37684266586ef9de60368d70049c1ed8d8803b", flash: true},
			{name: "glow-outer", filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1),
				sha256: "a1b572f225b2557049c93a829d37684266586ef9de60368d70049c1ed8d8803b", flash: true},
			{name: "glow-knockout", filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1, false, true),
				sha256: "a1b572f225b2557049c93a829d37684266586ef9de60368d70049c1ed8d8803b", flash: true},
			{name: "shadow-offset", filter: new DropShadowFilter(2, 270, 0x336699, 0.5, 2, 2, 1, 1),
				sha256: "dff0eff77311b0e42eb71d25de19635f2767a5d52803142f47a8999be8924877", flash: true},
			{name: "shadow-hide", filter: new DropShadowFilter(2, 270, 0x336699, 0.5, 2, 2, 1, 1, false, false, true),
				sha256: "dff0eff77311b0e42eb71d25de19635f2767a5d52803142f47a8999be8924877", flash: true}
		];
		for (entry in cases)
		{
			final target = seed.clone();
			target.applyFilter(seed, crop, offset, entry.filter);
			final actual = haxe.crypto.Sha256.encode(argb(target));
			#if !harness_capture
			if (entry.flash != true && actual != entry.sha256) throw "CPU filter " + entry.name + " produced " + actual + ".";
			#end
			log(entry.name + " " + actual);
			target.dispose();
		}
		seed.dispose();
	}

	static function checkBlurBoundaries():Void
	{
		final seed = new BitmapData(8, 6, true, 0);
		seed.fillRect(new Rectangle(0, 0, 6, 2), 0xFF482878);
		seed.fillRect(new Rectangle(0, 2, 4, 4), 0x8060A0E0);
		seed.fillRect(new Rectangle(4, 1, 2, 4), 0x40C040A8);
		seed.fillRect(new Rectangle(6, 4, 2, 2), 0xFF1CC5EB);
		final cases = [
			{name: "full", crop: seed.rect, offset: new Point(), blurX: 4, sha256: "bae499eaf42e39753bff4a9ee78ea68adda346cc39ab3482a5c9651659232a15"},
			{name: "source-left", crop: new Rectangle(-1, 0, 8, 6), offset: new Point(1, 1), blurX: 4,
				sha256: "756cb25f98e2db1cd93e26183a1a5acb7dda8c7d2045c36fe5d0349bdce6d3ea"},
			{name: "source-top", crop: new Rectangle(0, -1, 8, 6), offset: new Point(1, 1), blurX: 4,
				sha256: "756cb25f98e2db1cd93e26183a1a5acb7dda8c7d2045c36fe5d0349bdce6d3ea"},
			{name: "destination-right-bottom", crop: seed.rect, offset: new Point(3, 2), blurX: 4,
				sha256: "e1999b306ed7a0cfe257b79186a25736d3df582d150e7c4221b4bdb212b672c3"},
			{name: "destination-left-top", crop: seed.rect, offset: new Point(-2, -1), blurX: 4,
				sha256: "1629672caf39ef04f325a4ee99f265751d1ca9598c0208d0226b6e4ea1a262e1"},
			{name: "inside", crop: new Rectangle(1, 2, 5, 3), offset: new Point(1, 1), blurX: 4,
				sha256: "c40e1e5dd341926bb1de4c15605897bb4e15f3375b1f49c8408eb6cb8ae3a7a7"},
			{name: "one-column", crop: new Rectangle(2, 1, 1, 4), offset: new Point(1, 3), blurX: 2,
				sha256: "5deb6a5dae0587cb4f8d30cbe01751255aa81fa89cea08bf09e53d6b74220e6d"}
		];
		for (entry in cases)
		{
			final pixels = new StringBuf();
			for (quality in 1...4)
			{
				final target = seed.clone();
				target.applyFilter(seed, entry.crop, entry.offset, new BlurFilter(entry.blurX, 2, quality));
				pixels.add(argb(target));
				target.dispose();
			}
			final actual = haxe.crypto.Sha256.encode(pixels.toString());
			if (actual != entry.sha256) throw "Blur boundary " + entry.name + " produced " + actual + ".";
			log("blur-" + entry.name + " " + actual);
		}
		seed.dispose();
	}

	// Flash composites each mode from the source (AIR BevelFilter, GlowFilter and DropShadowFilter). The checks
	// assert what the documented composition implies, on a fresh target, so they hold without Flash bytes.
	static function checkFilterModes():Void
	{
		final source = new BitmapData(10, 10, true, 0);
		source.fillRect(new Rectangle(3, 3, 4, 4), 0xFF3080C0);
		source.setPixel32(4, 4, 0x80E04020);
		final opaque = 0xFF3080C0;
		final apply = (filter:BitmapFilter) -> {
			final target = new BitmapData(10, 10, true, 0);
			target.applyFilter(source, source.rect, new Point(), filter);
			return target;
		};
		final inside = (x:Int, y:Int) -> source.getPixel32(x, y) == opaque;
		final outside = (x:Int, y:Int) -> source.getPixel32(x, y) >>> 24 == 0;
		final every = (bitmap:BitmapData, region:(Int, Int)->Bool, test:Int->Bool) -> {
			var result = true;
			for (y in 0...10) for (x in 0...10) if (region(x, y) && !test(bitmap.getPixel32(x, y))) result = false;
			result;
		};
		final some = (bitmap:BitmapData, region:(Int, Int)->Bool, test:Int->Bool) -> !every(bitmap, region, pixel -> !test(pixel));
		final require = (condition:Bool, message:String) -> if (!condition) throw "Filter mode: " + message;
		final hashes = new Map<String, String>();
		final check = (name:String, bitmap:BitmapData) -> {
			hashes.set(name, haxe.crypto.Sha256.encode(argb(bitmap)));
			log("mode-" + name + " " + hashes.get(name));
		};
		final bevel = (type:String) -> new BevelFilter(2, 45, 0xFFFFFF, 1, 0x000000, 1, 2, 2, 1, 1, type);

		final blur = apply(new BlurFilter(3, 3, 1));
		require(some(blur, outside, pixel -> pixel >>> 24 != 0), "a fresh target receives the blurred source");
		check("blur-fresh", blur);

		final innerGlow = apply(new GlowFilter(0xFF2040, 1, 3, 3, 2, 1, true));
		require(every(innerGlow, outside, pixel -> pixel >>> 24 == 0), "an inner glow leaves the transparent field untouched");
		require(some(innerGlow, inside, pixel -> pixel != opaque), "an inner glow tints the shape");
		check("glow-inner", innerGlow);
		final outerGlow = apply(new GlowFilter(0xFF2040, 1, 3, 3, 2, 1));
		require(every(outerGlow, inside, pixel -> pixel == opaque), "an outer glow keeps the opaque interior");
		require(some(outerGlow, outside, pixel -> pixel >>> 24 != 0), "an outer glow reaches the field");
		check("glow-outer", outerGlow);
		final knockoutGlow = apply(new GlowFilter(0xFF2040, 1, 3, 3, 2, 1, false, true));
		require(every(knockoutGlow, inside, pixel -> pixel >>> 24 == 0), "a knockout glow clears the opaque source");
		require(some(knockoutGlow, outside, pixel -> pixel >>> 24 != 0), "a knockout glow keeps the glow");
		check("glow-knockout", knockoutGlow);

		final shadow = apply(new DropShadowFilter(2, 45, 0x102030, 0.75, 2, 2, 1, 1));
		require(every(shadow, inside, pixel -> pixel == opaque), "a drop shadow keeps the opaque interior");
		check("shadow", shadow);
		final innerShadow = apply(new DropShadowFilter(2, 45, 0x102030, 0.75, 2, 2, 1, 1, true));
		require(every(innerShadow, outside, pixel -> pixel >>> 24 == 0), "an inner shadow leaves the transparent field untouched");
		require(some(innerShadow, inside, pixel -> pixel != opaque), "an inner shadow darkens the shape");
		check("shadow-inner", innerShadow);
		final knockoutShadow = apply(new DropShadowFilter(2, 45, 0x102030, 0.75, 2, 2, 1, 1, false, true));
		require(every(knockoutShadow, inside, pixel -> pixel >>> 24 == 0), "a knockout shadow clears the opaque source");
		require(some(knockoutShadow, outside, pixel -> pixel >>> 24 != 0), "a knockout shadow keeps the shadow");
		check("shadow-knockout", knockoutShadow);
		final hiddenShadow = apply(new DropShadowFilter(2, 45, 0x102030, 0.75, 2, 2, 1, 1, false, false, true));
		require(every(hiddenShadow, (x, y) -> true, pixel -> pixel != opaque), "hideObject draws the shadow without the object");
		require(some(hiddenShadow, (x, y) -> true, pixel -> pixel >>> 24 != 0), "hideObject keeps the shadow");
		check("shadow-hide", hiddenShadow);

		final innerBevel = apply(bevel(BitmapFilterType.INNER));
		require(every(innerBevel, outside, pixel -> pixel >>> 24 == 0), "an inner bevel leaves the transparent field untouched");
		require(some(innerBevel, inside, pixel -> pixel != opaque), "an inner bevel lights the shape's edge");
		check("bevel-inner", innerBevel);
		final outerBevel = apply(bevel(BitmapFilterType.OUTER));
		require(every(outerBevel, inside, pixel -> pixel == opaque), "an outer bevel keeps the opaque interior");
		require(some(outerBevel, outside, pixel -> pixel >>> 24 != 0), "an outer bevel lights the field");
		check("bevel-outer", outerBevel);
		final fullBevel = apply(bevel(BitmapFilterType.FULL));
		require(some(fullBevel, inside, pixel -> pixel != opaque) && some(fullBevel, outside, pixel -> pixel >>> 24 != 0),
			"a full bevel lights both sides of the edge");
		check("bevel-full", fullBevel);

		for (group in [["glow-inner", "glow-outer", "glow-knockout"], ["shadow", "shadow-inner", "shadow-knockout", "shadow-hide"],
			["bevel-inner", "bevel-outer", "bevel-full"]])
			for (a in group) for (b in group) require(a == b || hashes.get(a) != hashes.get(b), a + " and " + b + " must differ");

		// A target that starts as the source reads the same pixels under either sampling, so the guarded hash holds.
		final colorMatrix = source.clone();
		colorMatrix.applyFilter(source, source.rect, new Point(),
			new ColorMatrixFilter([0.5, 0.25, 0, 0, 16, 0, 1, 0, 0, -8, 0.2, 0, 0.8, 0, 0, 0, 0, 0, 0.5, 32]));
		final actual = haxe.crypto.Sha256.encode(argb(colorMatrix));
		#if !js
		if (actual != "c35440eb4a45d72cfc87791f79e3d92c8f8ccb53a0b2f3d2f42c6ab607a193de") throw "Color matrix produced " + actual + ".";
		#end
		log("mode-color-matrix " + actual);
		source.dispose();
	}

	static function log(line:String):Void
	{
		#if js
		js.Browser.console.log(line);
		#else
		Sys.println(line);
		#end
	}

	static function argb(bitmap:BitmapData):String
	{
		return [for (y in 0...bitmap.height) for (x in 0...bitmap.width) StringTools.hex(bitmap.getPixel32(x, y), 8)].join("");
	}
}
