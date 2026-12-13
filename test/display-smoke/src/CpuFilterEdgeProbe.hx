import openfl.display.BitmapData;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BitmapFilterType;
import openfl.filters.BlurFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class CpuFilterEdgeProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final source = new BitmapData(5, 5, false, 0xFF008040);
		final seed = new BitmapData(9, 8, true, 0);
		seed.fillRect(new Rectangle(0, 1, 3, 3), 0xFF786048);
		seed.fillRect(new Rectangle(2, 2, 3, 3), 0x8060A0E0);
		if (seed.getPixel32(2, 2) != 0x80609FE1) throw "Native fillRect did not preserve the reference alpha rounding.";
		seed.setPixel32(0, 4, 0x40FF4010);
		seed.setPixel32(6, 5, 0xFFBBCCDD);
		final crop = new Rectangle(0, 1, 5, 4);
		final offset = new Point(-1, 2);
		final cases:Array<{name:String, filter:BitmapFilter, sha256:String}> = [
			{name: "blur", filter: new BlurFilter(2, 2, 1),
				sha256: "480e2de1f34681e7cd171a647ac7b7d889d905da410fb314d06ef865b0a53a43"},
			{name: "bevel-inner", filter: new BevelFilter(1, 45, 0xFFFFFF, 1, 0, 1, 2, 2, 1, 1, BitmapFilterType.INNER),
				sha256: "50de70a63e55ef88dd5adc90fc313b7d90872e578532852a2d8d196f54576cfc"},
			{name: "glow-inner", filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1, true),
				sha256: "a1b572f225b2557049c93a829d37684266586ef9de60368d70049c1ed8d8803b"},
			{name: "glow-outer", filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1),
				sha256: "a1b572f225b2557049c93a829d37684266586ef9de60368d70049c1ed8d8803b"},
			{name: "glow-knockout", filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1, false, true),
				sha256: "a1b572f225b2557049c93a829d37684266586ef9de60368d70049c1ed8d8803b"},
			{name: "shadow-offset", filter: new DropShadowFilter(2, 270, 0x336699, 0.5, 2, 2, 1, 1),
				sha256: "dff0eff77311b0e42eb71d25de19635f2767a5d52803142f47a8999be8924877"},
			{name: "shadow-hide", filter: new DropShadowFilter(2, 270, 0x336699, 0.5, 2, 2, 1, 1, false, false, true),
				sha256: "dff0eff77311b0e42eb71d25de19635f2767a5d52803142f47a8999be8924877"}
		];
		for (entry in cases)
		{
			final target = seed.clone();
			target.applyFilter(source, crop, offset, entry.filter);
			final actual = haxe.crypto.Sha256.encode(argb(target));
			if (actual != entry.sha256) throw "CPU filter " + entry.name + " produced " + actual + ".";
			Sys.println(entry.name + " " + actual);
			target.dispose();
		}
		seed.dispose();
		source.dispose();
		checkBlurBoundaries();
		Sys.println("PASS CPU filter edges");
	}

	static function checkBlurBoundaries():Void
	{
		final seed = new BitmapData(8, 6, true, 0);
		seed.fillRect(new Rectangle(0, 0, 6, 2), 0xFF482878);
		seed.fillRect(new Rectangle(0, 2, 4, 4), 0x8060A0E0);
		seed.fillRect(new Rectangle(4, 1, 2, 4), 0x40C040A8);
		seed.fillRect(new Rectangle(6, 4, 2, 2), 0xFF1CC5EB);
		final source = new BitmapData(8, 6, true, 0xFF002248);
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
				target.applyFilter(source, entry.crop, entry.offset, new BlurFilter(entry.blurX, 2, quality));
				pixels.add(argb(target));
				target.dispose();
			}
			final actual = haxe.crypto.Sha256.encode(pixels.toString());
			if (actual != entry.sha256) throw "Blur boundary " + entry.name + " produced " + actual + ".";
			Sys.println("blur-" + entry.name + " " + actual);
		}
		seed.dispose();
		source.dispose();
	}

	static function argb(bitmap:BitmapData):String
	{
		return [for (y in 0...bitmap.height) for (x in 0...bitmap.width) StringTools.hex(bitmap.getPixel32(x, y), 8)].join("");
	}
}
