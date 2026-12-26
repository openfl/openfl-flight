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
import haxe.ds.ObjectMap;
import js.html.CanvasElement;
import js.html.Element;
import js.html.webgl.WebGL2RenderingContext;
import js.Syntax;
import js.lib.Map;
import js.lib.Proxy;
import openfl.display.DisplayObject;
import openfl.display.Graphics;
import openfl.display.Tilemap;

private typedef GraphicsRenderResult =
{
	var revision:Int;
	var software:Bool;
	var hardware:Bool;
	var transform:Bool;
}

/** Renders a Flight 2D scene on a browser canvas. The caller owns the canvas and scene. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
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
	private final capture:Bool;
	private final renderedGraphics = new ObjectMap<Graphics, GraphicsRenderResult>();

	public function new(canvas:CanvasElement, ?options:GlContextOptions, ?mode:String, ?domElement:Element, capture:Bool = false)
	{
		this.canvas = canvas;
		this.capture = capture;
		if (mode == "canvas" || mode == "dom")
		{
			alternate = new FlightWebAlternateFrame(canvas, domElement, graphics -> recordGraphics(graphics, true, domElement != null));
			return;
		}
		// Stage clears to an opaque background. Preserve its RGB when a blend mode subtracts alpha.
		try
		{
			context = cast HostWeb.createWebGlContext(canvas, options == null ? {contextAttributes: {alpha: false}} : options);
			#if !openfl_flight_no_canvas_commit
			openfl._internal.flight.WebGlCanvasCommit.install(context);
			#end
		}
		catch (error:Dynamic)
		{
			// As Lime's HTML5 window does, draw with the canvas renderer when the browser gives no WebGL context
			// (WebGL disabled, a GPU process that failed to start, or too many live contexts).
			if (capture) throw error;
			context = null;
			alternate = new FlightWebAlternateFrame(canvas, null, graphics -> recordGraphics(graphics, true, false));
			return;
		}
		createRenderer(cast context);
	}

	public var usesCanvasFallback(get, never):Bool;

	private function get_usesCanvasFallback():Bool return context == null && alternate != null && alternate.domState == null;

	public function enableDomStage3D():Bool
	{
		if (alternate?.domState == null) return false;
		context = cast HostWeb.createWebGlContext(canvas, {contextAttributes: {alpha: false}});
		if (context == null) return false;
		#if !openfl_flight_no_canvas_commit
		openfl._internal.flight.WebGlCanvasCommit.install(context);
		#end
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
		renderOptions.canvasShapeCommands = cast FlightWebCanvasCommands.table();
		renderOptions.shapeRasterizer = Scene2DCanvas.createCanvasShapeRasterizer(textureResolvers);
		state = RenderGl.createGlRenderState(gl, renderOptions);
		RenderGl.enableGlBlendModeSupport(state);
		FlightWebGraphicsShaders.enable(state, (graphics, software) -> recordGraphics(graphics, software));
		Scene2DGl.enableGlClipSupport(state);
		target = RenderGl.createGlScreenRenderTarget(gl);
		bitmapCaches = new FlightWebBitmapCaches(state, renderOptions, (graphics, software) -> recordGraphics(graphics, software));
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
		renderedGraphics.clear();
		if (displayRoot != null) syncTiles(displayRoot);
		if (alternate != null && (state == null || context.isContextLost()))
		{
			alternate.render(root, backgroundColor, transform);
			acknowledgeGraphics();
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
		acknowledgeGraphics();
	}

	private function acknowledgeGraphics():Void
	{
		for (graphics => result in renderedGraphics)
		{
			if (result.revision != graphics.__renderRevision) continue;
			graphics.__acknowledgeRender(result.software, result.hardware);
			if (result.transform) graphics.__transformDirty = false;
		}
		renderedGraphics.clear();
	}

	private function recordGraphics(graphics:Graphics, software:Bool, transform:Bool = false):Void
	{
		final revision = graphics.__renderRevision;
		software = capture || software;
		final current = renderedGraphics.get(graphics);
		if (current == null) renderedGraphics.set(graphics, {revision: revision, software: software, hardware: !software, transform: transform});
		else
		{
			if (current.revision != revision) current.revision = -1;
			current.software = current.software || software;
			current.hardware = current.hardware || !software;
			current.transform = current.transform || transform;
		}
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
		renderedGraphics.clear();
		RenderGl.destroyGlRenderState(state);
		bitmapCaches = null;
		state = null;
		target = null;
	}
}
#end
