package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flight.BitmapRegion;
import flight.FlightNode;
import flighthost.CairoImageContext;
import flighthost.RenderContext;
import flighthost.RenderContextAttributes;
import flighthost.RenderContextType;
import haxe.io.Bytes;
import openfl.display.CairoRenderer;
import openfl.display.Stage;

/** Presents the Cairo display list as one Flight bitmap. **/
@:noCompletion
@:access(flighthost.RenderContext)
@:access(openfl.display.CairoRenderer)
class FlightCairoStageFrame
{
	public final renderContext:RenderContext;

	private final renderer:CairoRenderer;
	private var pixels:Bytes;
	private var sprite:FlightNode;
	private var bitmap:flight.Bitmap;
	private var region:BitmapRegion;

	public function new(context:CairoImageContext, attributes:RenderContextAttributes)
	{
		renderContext = new RenderContext(RenderContextType.CAIRO, attributes);
		renderContext.cairo = context;
		renderer = new CairoRenderer(context);
	}

	public function draw(stage:Stage, width:Int, height:Int):FlightNode
	{
		if (renderContext.cairo.width != width || renderContext.cairo.height != height)
		{
			final resized = new CairoImageContext(width, height);
			renderContext.cairo.close();
			renderContext.cairo = resized;
			renderer.cairo = resized;
			releaseBitmap();
		}
		if (sprite == null)
		{
			pixels = Bytes.alloc(width * height * 4);
			bitmap = BitmapStorage.createPremultiplied(width, height, 0);
			region = flight.Bitmap.createBitmapRegion(bitmap, 0, 0, width, height);
			sprite = flight.Scene2D.createSprite();
			BitmapSpriteTexture.assign(sprite, bitmap, false);
		}

		FlightCairoBitmapDraw.drawStage(renderContext.cairo, renderer, stage);
		renderContext.cairo.copyPixels(pixels);
		final data = pixels.getData();
		#if hl
		flight.Bitmap.writeBitmapPixels(region, data.bytes, pixels.length);
		#else
		// Keep the native pointer typed across the FFI call.
		final pointer:cpp.Star<cpp.Void> = cast cpp.Pointer.arrayElem(data, 0).ptr;
		flight._cpp._fn.Bitmap.writeBitmapPixels(region, pointer, pixels.length);
		#end
		return sprite;
	}

	public function close():Void
	{
		releaseBitmap();
		renderContext.cairo.close();
		renderContext.cairo = null;
		renderer.cairo = null;
	}

	private function releaseBitmap():Void
	{
		FlightNode.freeNullable(sprite);
		sprite = null;
		if (region != null) flight.Bitmap.freeBitmapRegion(region);
		region = null;
		BitmapStorage.dispose(bitmap);
		bitmap = null;
		pixels = null;
	}
}
#end
