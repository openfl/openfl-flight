package format.gfx;

// The svg library's byte serialiser, which SVGRenderer.toBytes names but the rasteriser never uses: only its type
class GfxBytes extends Gfx
{
	public function new(?inBuffer:Dynamic, inFlags:Int = 0)
	{
		super();
	}
}
