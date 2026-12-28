package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flight.BitmapRegion;
import flight.FlightNode;
import lime._internal.flight.CairoImageContext;
import lime._internal.flight.HostRenderContext as RenderContext;
import lime.graphics.RenderContextAttributes;
import lime.graphics.RenderContextType;
import haxe.io.Bytes;
import openfl.display.CairoRenderer;
import openfl.display.Stage;
import openfl.display._internal.FlightCairoBitmapDraw.FlightCairoInputs;

/** Presents the Cairo display list as one Flight bitmap. **/
@:noCompletion
@:access(lime._internal.flight.HostRenderContext)
@:access(openfl.display.CairoRenderer)
class FlightCairoStageFrame
{
	public final renderContext:RenderContext;

	private final renderer:CairoRenderer;
	private var pixels:Bytes;
	private var sprite:FlightNode;
	private var bitmap:flight.Bitmap;
	private var region:BitmapRegion;
	private var inputs:FlightCairoInputs;

	public function new(context:CairoImageContext, attributes:RenderContextAttributes)
	{
		renderContext = new RenderContext(RenderContextType.CAIRO, attributes);
		renderContext.cairo = context;
		renderer = @:privateAccess CairoRenderer.__forContext(context);
	}

	public function draw(stage:Stage, width:Int, height:Int, dirty:Bool):FlightNode
	{
		if (renderContext.cairo.width != width || renderContext.cairo.height != height)
		{
			final resized = new CairoImageContext(width, height);
			renderContext.cairo.close();
			renderContext.cairo = resized;
			renderer.cairo = @:privateAccess CairoRenderer.__wrap(renderer.cairo, resized);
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

		#if !openfl_always_render
		if (!dirty && inputs != null && !inputs.hasChanged()) return sprite;
		#end
		inputs = null;
		final drawnInputs = new FlightCairoInputs();
		FlightCairoBitmapDraw.drawStage(renderContext.cairo, renderer, stage, drawnInputs, dirty);
		renderContext.cairo.copyPixels(pixels);
		final data = pixels.getData();
		#if hl
		flight.Bitmap.writeBitmapPixels(region, data.bytes, pixels.length);
		#else
		// Keep the native pointer typed across the FFI call.
		final pointer:cpp.Star<cpp.UInt8> = cast cpp.Pointer.arrayElem(data, 0).ptr;
		flight._cpp._fn.Bitmap.writeBitmapPixels(region, pointer, pixels.length);
		#end
		inputs = drawnInputs;
		return sprite;
	}

	public function invalidate():Void
	{
		inputs = null;
	}

	public function close():Void
	{
		releaseBitmap();
		renderContext.cairo.close();
		renderContext.cairo = null;
		renderer.cairo = null;
		renderer.__stage = null;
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
		inputs = null;
	}
}
#end
