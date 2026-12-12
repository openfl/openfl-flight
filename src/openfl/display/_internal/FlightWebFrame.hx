package openfl.display._internal;

#if openfl_flight_web
import flight.esm.HostWeb;
import flight.esm.Render;
import flight.esm.RenderGl;
import flight.esm.Scene2DCanvas;
import flight.esm.Scene2DGl;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.types.geometry.Types.Matrix;
import flight.esm.types.render_gl.Types.GlContext;
import flight.esm.types.render_gl.Types.GlContextOptions;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlRenderStateOptions;
import flight.esm.types.render_gl.Types.GlScreenRenderTarget;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget;
import js.html.CanvasElement;
import js.html.Element;
import js.html.webgl.WebGL2RenderingContext;
import js.Syntax;
import js.lib.Map;
import js.lib.Proxy;
import openfl.display.DisplayObject;
import openfl.display.Tilemap;

/** Renders a Flight 2D scene on a browser canvas. The caller owns the canvas and scene. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Tilemap)
class FlightWebFrame
{
	public var context(default, null):WebGL2RenderingContext;
	@:allow(openfl.display.Stage3D)
	private var state:GlRenderState;
	private var target:GlScreenRenderTarget;
	private var readableTarget:GlTextureRenderTarget;
	private var bitmapCaches:FlightWebBitmapCaches;
	private var alternate:FlightWebAlternateFrame;
	private final canvas:CanvasElement;

	public function new(canvas:CanvasElement, ?options:GlContextOptions, ?mode:String, ?domElement:Element)
	{
		this.canvas = canvas;
		if (mode == "canvas" || mode == "dom")
		{
			alternate = new FlightWebAlternateFrame(canvas, domElement);
			return;
		}
		// Stage clears to an opaque background. Preserve its RGB when a blend mode subtracts alpha.
		context = cast HostWeb.createWebGlContext(canvas, options == null ? {contextAttributes: {alpha: false}} : options);
		createRenderer(cast context);
	}

	public function enableDomStage3D():Bool
	{
		if (alternate?.domState == null) return false;
		context = cast HostWeb.createWebGlContext(canvas, {contextAttributes: {alpha: false}});
		if (context == null) return false;
		createRenderer(cast context);
		alternate.domState.element.style.zIndex = "1";
		return true;
	}

	public function restoreContext():Void
	{
		if (context == null || state != null) return;
		// WebGL keeps the same object after restoring the device. Flight caches GPU objects by context identity.
		final methods = new Map<Dynamic, Dynamic>();
		final restored = new Proxy(context, {get: (target, name, _) -> {
			final value:Dynamic = Syntax.code("{0}[{1}]", target, name);
			if (!Reflect.isFunction(value)) return value;
			if (!methods.has(name)) methods.set(name, Syntax.code("{0}.bind({1})", value, target));
			return methods.get(name);
		}});
		createRenderer(cast restored);
	}

	private function createRenderer(gl:GlContext):Void
	{
		if (alternate != null)
		{
			state = RenderGl.createGlRenderState(gl, cast Scene2DGl.glScene2DRenderPreset);
			target = RenderGl.createGlScreenRenderTarget(gl);
			return;
		}
		final textureResolvers = Scene2DCanvas.createCanvasTextureResolvers(HostWeb.webHostCanvas);
		Scene2DCanvas.registerCanvasBitmapTextureResolver(HostWeb.webHostImage, textureResolvers);
		var renderOptions:GlRenderStateOptions = Syntax.code("({...{0}, canvasHost: {1}, imageHost: {2}})", Scene2DGl.glScene2DRenderPreset,
			HostWeb.webHostCanvas, HostWeb.webHostImage);
		renderOptions.canvasShapeCommands = cast Scene2DCanvas.canvasShapeCommandTable();
		renderOptions.shapeRasterizer = Scene2DCanvas.createCanvasShapeRasterizer(textureResolvers);
		state = RenderGl.createGlRenderState(gl, renderOptions);
		RenderGl.enableGlBlendModeSupport(state);
		FlightWebGraphicsShaders.enable(state);
		Scene2DGl.enableGlClipSupport(state);
		target = RenderGl.createGlScreenRenderTarget(gl);
		bitmapCaches = new FlightWebBitmapCaches(state, renderOptions);
	}

	public function canRender():Bool
	{
		return alternate != null || (state != null && !context.isContextLost());
	}

	public function setSmoothing(allowSmoothing:Bool):Void
	{
		if (state != null) state.allowSmoothing = allowSmoothing;
		if (alternate != null && alternate.canvasState != null) alternate.canvasState.allowSmoothing = allowSmoothing;
	}

	/** Draws the Stage background, an optional Stage3D layer, and then the 2D display list. **/
	public function render(root:DisplayNode, backgroundColor:Int, ?beforeDisplayList:Void->Void, ?transform:Matrix, ?displayRoot:DisplayObject):Void
	{
		if (!canRender()) return;
		if (displayRoot != null) syncTiles(displayRoot);
		if (alternate != null && (state == null || context.isContextLost()))
		{
			alternate.render(root, backgroundColor, transform);
			return;
		}
		target.width = context.drawingBufferWidth;
		target.height = context.drawingBufferHeight;
		if (displayRoot != null && bitmapCaches != null) bitmapCaches.update(displayRoot, transform);
		final readable = bitmapCaches != null && bitmapCaches.hasBackdrop && context.getContextAttributes().antialias;
		if (readable)
		{
			// WebGL cannot resolve a rectangle of the multisampled canvas to a smaller texture.
			if (readableTarget == null)
				readableTarget = GlContract.createGlTextureRenderTarget(state, {width: target.width, height: target.height, depth: "depth-stencil"});
			else
				GlContract.resizeGlTextureRenderTarget(state, readableTarget, target.width, target.height);
		}
		if (alternate == null) Render.prepareScene2DRender(state, root);
		var pass = RenderGl.beginGlRenderPass(state, readable ? readableTarget : target, {
			color: [((backgroundColor >> 16) & 0xFF) / 255, ((backgroundColor >> 8) & 0xFF) / 255, (backgroundColor & 0xFF) / 255, 1.0],
			stencil: 0
		});
		try
		{
			if (beforeDisplayList != null) beforeDisplayList();
			if (alternate == null) Scene2DGl.renderGlScene2D(pass, root, transform);
		}
		catch (error:Dynamic)
		{
			RenderGl.endGlRenderPass(pass);
			throw error;
		}
		RenderGl.endGlRenderPass(pass);
		if (readable) GlContract.presentGlRenderTarget(state, readableTarget, target);
		if (alternate != null) alternate.render(root, backgroundColor, transform, true);
	}

	private static function syncTiles(source:DisplayObject):Void
	{
		if (Std.isOfType(source, Tilemap)) (cast source : Tilemap).__syncFlightTiles();
		if (source.__children != null)
			for (child in source.__children) syncTiles(child);
	}

	public function close():Void
	{
		if (alternate != null)
		{
			alternate.close();
			alternate = null;
		}
		loseContext();
		context = null;
	}

	public function loseContext():Void
	{
		if (state == null) return;
		bitmapCaches?.close();
		if (readableTarget != null) GlContract.destroyGlTextureRenderTarget(readableTarget);
		readableTarget = null;
		RenderGl.destroyGlRenderState(state);
		bitmapCaches = null;
		state = null;
		target = null;
	}
}
#end
