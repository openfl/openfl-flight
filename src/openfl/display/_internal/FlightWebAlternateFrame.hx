package openfl.display._internal;

#if openfl_flight_web
import flight.esm.HostWeb;
import flight.esm.Render;
import flight.esm.Scene2DCanvas;
import flight.esm.Scene2DDom;
import flight.esm.Surface;
import flight.esm.types.geometry.Types.Matrix;
import flight.esm.types.scene2d_canvas.Types.CanvasRenderState;
import flight.esm.types.scene2d_canvas.Types.CanvasScreenRenderTarget;
import flight.esm.types.scene2d_dom.Types.DomRenderState;
import js.html.CanvasElement;
import js.html.Element;
import js.Syntax;

@:noCompletion
class FlightWebAlternateFrame
{
	public final canvasState:CanvasRenderState;
	public final domState:DomRenderState;
	private final canvas:CanvasElement;
	private final surface:flight.esm.types.surface.Types.CanvasSurface;
	private final target:CanvasScreenRenderTarget;

	public function new(canvas:CanvasElement, domElement:Element)
	{
		this.canvas = canvas;
		if (domElement == null)
		{
			surface = Surface.createCanvasSurfaceFromNativeHandle(HostWeb.webHostCanvas, canvas);
			if (surface == null) throw new haxe.Exception("Flight could not acquire a Canvas2D surface.");
			final textureResolvers = Scene2DCanvas.createCanvasTextureResolvers(HostWeb.webHostCanvas);
			Scene2DCanvas.registerCanvasBitmapTextureResolver(HostWeb.webHostImage, textureResolvers);
			canvasState = Scene2DCanvas.createCanvasRenderState(Syntax.code("({...{0}, canvasHost: {1}, canvasTextureResolvers: {2}})",
				Scene2DCanvas.canvasScene2DRenderPreset, HostWeb.webHostCanvas, textureResolvers));
			Scene2DCanvas.enableCanvasClip(canvasState);
			target = Scene2DCanvas.createCanvasScreenRenderTarget(surface);
		}
		else
		{
			domState = Scene2DDom.createDomRenderState(domElement, cast Scene2DDom.domScene2DRenderPreset);
		}
	}

	public function render(root:DisplayNode, background:Int, transform:Matrix, stage3DBackdrop:Bool = false):Void
	{
		if (canvasState != null)
		{
			target.width = canvas.width;
			target.height = canvas.height;
			Render.prepareScene2DRender(canvasState, root);
			final pass = Scene2DCanvas.beginCanvasRenderPass(canvasState, target, {
				color: [((background >> 16) & 255) / 255, ((background >> 8) & 255) / 255, (background & 255) / 255, 1]
			});
			try Scene2DCanvas.renderCanvasScene2D(pass, root, transform) catch (error:Dynamic)
			{
				Scene2DCanvas.endCanvasRenderPass(pass);
				throw error;
			}
			Scene2DCanvas.endCanvasRenderPass(pass);
		}
		else
		{
			final element = domState.element;
			element.style.width = canvas.style.width;
			element.style.height = canvas.style.height;
			element.style.backgroundColor = stage3DBackdrop ? "transparent" : "#" + StringTools.hex(background & 0xFFFFFF, 6);
			Render.prepareScene2DRender(domState, root);
			Scene2DDom.renderDomScene2D(domState, root, transform);
			element.style.position = "absolute";
		}
	}

	public function close():Void
	{
		if (canvasState != null)
		{
			Scene2DCanvas.destroyCanvasRenderState(canvasState);
			Surface.destroyCanvasSurface(HostWeb.webHostCanvas, surface);
		}
		else domState.element.remove();
	}
}
#end
