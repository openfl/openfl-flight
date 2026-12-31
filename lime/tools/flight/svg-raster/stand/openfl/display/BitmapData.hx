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
		if (Std.isOfType(source, Shape)) canvas.drawGraphics((cast source : Shape).graphics);
		else if (Std.isOfType(source, Sprite)) canvas.drawGraphics((cast source : Sprite).graphics);
	}

	function get_width():Int return canvas.width;
	function get_height():Int return canvas.height;
}
