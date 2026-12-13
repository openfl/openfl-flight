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
			final pixels = [for (y in 0...target.height) for (x in 0...target.width) StringTools.hex(target.getPixel32(x, y), 8)].join("");
			final actual = haxe.crypto.Sha256.encode(pixels);
			if (actual != entry.sha256) throw "CPU filter " + entry.name + " produced " + actual + ".";
			Sys.println(entry.name + " " + actual);
			target.dispose();
		}
		seed.dispose();
		source.dispose();
		Sys.println("PASS CPU filter edges");
	}
}
