package openfl.display;

class BitmapData
{
	public var width(get, never):Int;
	public var height(get, never):Int;

	@:allow(SVGRaster) var canvas:RasterCanvas;

	public function new(width:Int, height:Int, transparent:Bool = true, fillColor:UInt = 0xFFFFFFFF)
	{
		final alpha = transparent ? (((fillColor : Int) >>> 24) & 0xFF) / 255 : 1.0;
		canvas = new RasterCanvas(width, height, (fillColor : Int) & 0xFFFFFF, alpha);
	}

	public function draw(source:DisplayObject):Void
	{
		final graphics = Std.isOfType(source, Shape) ? (cast source : Shape).graphics
			: Std.isOfType(source, Sprite) ? (cast source : Sprite).graphics : null;
		if (graphics == null) return;
		// Stock draws through its Graphics cache, which reaches only Graphics.cacheClip(); its origin is a whole pixel, so
		// the cache's pixels are the target's and what lies outside it is what stock loses
		final clip = graphics.cacheClip();
		if (clip == null) return;
		final before = canvas.pixels.copy();
		canvas.drawGraphics(graphics);
		for (y in 0...canvas.height)
			for (x in 0...canvas.width)
				if (x < clip.x || y < clip.y || x >= clip.x + clip.width || y >= clip.y + clip.height)
					for (c in 0...4)
						canvas.pixels[(y * canvas.width + x) * 4 + c] = before[(y * canvas.width + x) * 4 + c];
	}

	function get_width():Int return canvas.width;
	function get_height():Int return canvas.height;
}
