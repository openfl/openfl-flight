package openfl.display;

#if !flash
import flight.Application as FlightApplication;
import flight.Sdk.*;
import flight.Signals as FlightSignals;
import flight.Bitmap as FlightBitmap;
import flight._internal._UInt8ClampedArray as FlightUInt8ClampedArray;
import flight.types.ApplicationWindow as FlightApplicationWindow;
import flight.types.Bitmap as FlightBitmapHandle;
import flight.types.CanvasTextureResolvers as FlightCanvasTextureResolvers;
import flight.types.Host as FlightHost;
import flight.types.Texture as FlightTexture;
#if (lime_cairo && !js)
import flight._internal.backend.NativeScratchCanvas;
import haxe.ds.ObjectMap;
#end
#end
#if lime
import lime.app.Application;
import lime.graphics.RenderContext;
import lime.graphics.RenderContextType;
import lime.ui.Window as LimeWindow;
import lime.ui.WindowAttributes;
#end

/**
	The Window class is a Lime Window instance that automatically
	initializes an OpenFL stage for the current window.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(flight._Scene2DCanvas)
@:access(flight._Scene2DGl)
@:access(flight._RenderGl)
@:access(flight._EffectsGl)
@:access(flight._Render)
@:access(openfl.filters.BitmapFilter)
@:access(openfl.display.LoaderInfo)
@:access(openfl.display.Application)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Stage)
@:access(openfl.display3D.Context3D)
@SuppressWarnings("checkstyle:FieldDocComment")
class Window #if lime extends LimeWindow #end
{
	#if !lime
	public var application(default, null):Application;
	@SuppressWarnings("checkstyle:Dynamic") public var context:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var cursor:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var display:Dynamic;
	@:isVar public var frameRate(get, set):Float;
	@:isVar public var fullscreen(get, set):Bool;
	@:isVar public var height(get, set):Int;
	@:isVar public var scale(get, set):Float;
	public var stage(default, null):Stage;
	@:isVar public var textInputEnabled(get, set):Bool;
	@:isVar public var width(get, set):Int;
	@:isVar public var x(get, set):Int;
	@:isVar public var y(get, set):Int;
	@:isVar public var title(get, set):String;
	@:isVar public var visible(get, set):Bool;
	@:isVar public var minimized(get, set):Bool;
	@:isVar public var maximized(get, set):Bool;
	public var id(default, null):Int;
	@SuppressWarnings("checkstyle:Dynamic") public var onActivate:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onDeactivate:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onFocusIn:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onFocusOut:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMove:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onResize:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMinimize:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMaximize:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onRestore:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onClose:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onRenderContextLost:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onRenderContextRestored:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onDropFile:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onEnter:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onExpose:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onFullscreen:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onKeyDown:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onKeyUp:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onLeave:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseDown:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseMove:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseMoveRelative:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseUp:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseWheel:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onRender:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onTextEdit:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onTextInput:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var __attributes:Dynamic;

	@:noCompletion private var __frameRate:Float;
	@:noCompletion private var __fullscreen:Bool;
	@:noCompletion private var __height:Int;
	@:noCompletion private var __maximized:Bool;
	@:noCompletion private var __minimized:Bool;
	@:noCompletion private var __scale:Float;
	@:noCompletion private var __textInputEnabled:Bool;
	@:noCompletion private var __title:String;
	@:noCompletion private var __visible:Bool;
	@:noCompletion private var __width:Int;
	@:noCompletion private var __x:Int;
	@:noCompletion private var __y:Int;
	#end

	#if !flash
	@:noCompletion private var __flightHost:FlightHost;
	@:noCompletion private var __flightRenderState:Dynamic;
	#if lime
	private var __stage3DProgram:flight.types.GlFullscreenProgram;
	private var __stage3DRendered:Bool;
	#end
	@:noCompletion private var __flightGlCacheState:Dynamic;
	@:noCompletion private var __flightGlTexturePool:Dynamic;
	@:noCompletion private var __flightWindow:FlightApplicationWindow;
	@:noCompletion private var __usingCanvas:Bool;
	#if (lime_cairo && !js)
	@:noCompletion private static final __flightBitmapCanvases:ObjectMap<FlightBitmapHandle,
		{canvas:NativeScratchCanvas, version:Float}> = new ObjectMap();
	#end
	#end

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function new(application:Application, attributes:#if lime WindowAttributes #else Dynamic #end)
	{
		var normalizedAttributes:Dynamic = attributes == null ? {} : attributes;
		#if lime
		super(application, attributes);
		#else
		this.application = application;
		__attributes = normalizedAttributes;
		context = Reflect.hasField(normalizedAttributes, "context") ? Reflect.field(normalizedAttributes, "context") : null;
		cursor = null;
		display = null;
		__frameRate = cast null;
		__fullscreen = false;
		__height = 0;
		__maximized = false;
		__minimized = false;
		__scale = 1;
		__textInputEnabled = false;
		__title = Reflect.hasField(normalizedAttributes, "title") ? Reflect.field(normalizedAttributes, "title") : "";
		__visible = true;
		__width = 0;
		__x = 0;
		__y = 0;
		id = -1;
		#end

		#if !flash
		__flightHost = openfl.display.Application.__getFlightHost(cast application);
		__flightWindow = FlightApplication.createApplicationWindow();
		#if lime
		__flightWindow.title = title;
		__flightWindow.x = x;
		__flightWindow.y = y;
		__flightWindow.width = width;
		__flightWindow.height = height;
		#if js
		__flightWindow.devicePixelRatio =
			(Reflect.hasField(normalizedAttributes, "allowHighDPI") && Reflect.field(normalizedAttributes, "allowHighDPI"))
			? js.Browser.window.devicePixelRatio : 1.0;
		#else
		__flightWindow.devicePixelRatio = __scale > 0 ? __scale : 1.0;
		#end
		__flightWindow.fullscreen = fullscreen;
		__flightWindow.minimized = minimized;
		__flightWindow.maximized = maximized;
		__flightWindow.visible = visible;
		#else
		__flightWindow.title = Reflect.hasField(normalizedAttributes, "title") ? Reflect.field(normalizedAttributes, "title") : "";
		__flightWindow.resizable = Reflect.hasField(normalizedAttributes, "resizable") ? Reflect.field(normalizedAttributes, "resizable") : false;
		__flightWindow.minimized = Reflect.hasField(normalizedAttributes, "minimized") ? Reflect.field(normalizedAttributes, "minimized") : false;
		__flightWindow.maximized = Reflect.hasField(normalizedAttributes, "maximized") ? Reflect.field(normalizedAttributes, "maximized") : false;
		__flightWindow.visible = true;

		onActivate = __flightWindow.onActivate;
		onDeactivate = __flightWindow.onDeactivate;
		onFocusIn = __flightWindow.onFocusIn;
		onFocusOut = __flightWindow.onFocusOut;
		onMove = __flightWindow.onMove;
		onResize = __flightWindow.onResize;
		onMinimize = __flightWindow.onMinimize;
		onMaximize = __flightWindow.onMaximize;
		onRestore = __flightWindow.onRestore;
		onClose = __flightWindow.onClose;
		onRenderContextLost = __flightWindow.onRenderContextLost;
		onRenderContextRestored = __flightWindow.onRenderContextRestored;
		onDropFile = __flightWindow.onDropFile;
		onFullscreen = __flightWindow.onFullscreenChanged;
		onEnter = FlightSignals.createSignal();
		onExpose = FlightSignals.createSignal();
		onKeyDown = FlightSignals.createSignal();
		onKeyUp = FlightSignals.createSignal();
		onLeave = FlightSignals.createSignal();
		onMouseDown = FlightSignals.createSignal();
		onMouseMove = FlightSignals.createSignal();
		onMouseMoveRelative = FlightSignals.createSignal();
		onMouseUp = FlightSignals.createSignal();
		onMouseWheel = FlightSignals.createSignal();
		onRender = FlightSignals.createSignal();
		onTextEdit = FlightSignals.createSignal();
		onTextInput = FlightSignals.createSignal();

		if (openfl.display.Application.__hasFlightWindowHost())
		{
			FlightApplication.openWindow(cast __flightHost, __flightWindow, {
				title: __flightWindow.title,
				width: Reflect.hasField(normalizedAttributes, "width") ? Reflect.field(normalizedAttributes, "width") : 0,
				height: Reflect.hasField(normalizedAttributes, "height") ? Reflect.field(normalizedAttributes, "height") : 0,
				resizable: __flightWindow.resizable,
				minimized: __flightWindow.minimized,
				maximized: __flightWindow.maximized,
				visible: __flightWindow.visible
			});
		}
		#end
		#end

		#if (!flash && !macro)
		#if commonjs
		if (Reflect.hasField(normalizedAttributes, "stage"))
		{
			stage = Reflect.field(normalizedAttributes, "stage");
			stage.window = this;
			Reflect.deleteField(normalizedAttributes, "stage");
		}
		else
		#end
		var contextAttributes:Dynamic = Reflect.hasField(normalizedAttributes, "context") ? Reflect.field(normalizedAttributes, "context") : null;
		stage = new Stage(this,
			contextAttributes != null && Reflect.hasField(contextAttributes, "background") ? Reflect.field(contextAttributes, "background") : 0xFFFFFF);
		if (stage.loaderInfo == null) stage.__loaderInfo = LoaderInfo.create(null);

		if (Reflect.hasField(normalizedAttributes, "parameters"))
		{
			try
			{
				stage.loaderInfo.parameters = Reflect.field(normalizedAttributes, "parameters");
			}
			catch (e) {}
		}

		stage.__setLogicalSize(Std.int(__flightWindow.width), Std.int(__flightWindow.height));

		if (Reflect.hasField(normalizedAttributes, "resizable") && !Reflect.field(normalizedAttributes, "resizable"))
		{
			stage.scaleMode = StageScaleMode.SHOW_ALL;
		}

		#if lime
		application.addModule(stage);
		#end
		#else
		// TODO (Flight): attach the Flash display root when that backend exists.
		stage = null;
		#end
	}

	#if (lime && !flash)
	@:noCompletion private function __attachFlightWindow():Void
	{
		if (__flightWindow == null) return;
		FlightApplication.attachWindow(cast __flightHost, __flightWindow, cast this, cast "host");
	}

	@:noCompletion private function __createFlightRenderState():Void
	{
		if (__flightRenderState != null || stage == null || context == null) return;

		__usingCanvas = context.type == RenderContextType.CAIRO #if js || context.type == RenderContextType.CANVAS #end;
		var backgroundColor = stage.__getFlightBackgroundColor();

		if (__usingCanvas)
		{
			#if js
			var surfaceCreator = flight.HostWeb.createWebCanvasRenderSurfaceCreator();
			var surface:flight._internal.dom.HTMLCanvasElement = cast context.canvas2D.canvas;
			#elseif lime_cairo
			var surfaceCreator = flight.Scene2DCairo.createCairoRenderSurfaceCreator();
			var surface = flight.Scene2DCairo.createCairoSurface(this);
			#end
			#if (js || lime_cairo)
			__flightRenderState = createCanvasRenderState(createCanvasRenderSurface(surfaceCreator, surface, {pixelRatio: scale}),
				scene2dCanvasPipeline, createCanvasTextureResolvers(surfaceCreator), {
					pixelRatio: scale,
					backgroundColor: backgroundColor,
					sceneGraphSyncPolicy: "requiresInvalidation"
				});
			registerRenderer(__flightRenderState, SpriteKind, cast defaultCanvasSpriteRenderer);
			registerRenderer(__flightRenderState, ShapeKind, cast defaultCanvasShapeRenderer);
			registerRenderer(__flightRenderState, TextLabelKind, cast defaultCanvasTextLabelRenderer);
			registerRenderer(__flightRenderState, RichTextKind, cast defaultCanvasRichTextRenderer);
			registerCanvasShapeCommands(__flightRenderState, defaultCanvasShapeCommands);
			registerCanvasImageTextureResolver(getCanvasRenderStateTextureResolvers(__flightRenderState));
			__registerFlightCanvasBitmapResolver(__flightHost, getCanvasRenderStateTextureResolvers(__flightRenderState));
			enableCanvasBlendMode(__flightRenderState);
			#else
			throw "This Lime build does not include Cairo support.";
			#end
		}
		else
		{
			var surface = flight.hostLime.GlSurface.createGlSurface(this);
			__flightRenderState = createGlRenderState(createGlContextState(createGlContextFromCanvasElement(surface,
				{contextAttributes: {alpha: false, preserveDrawingBuffer: true}})), scene2dGlPipeline, {
				pixelRatio: scale,
				backgroundColor: backgroundColor,
				sceneGraphSyncPolicy: "requiresInvalidation"
			});
			(cast __flightRenderState : flight.types.RenderState).renderTransform2D =
				computeWindowDeviceTransform(__flightWindow, createMatrix());
			registerGlStandardMaterial(__flightRenderState);
			registerStandardGlTextureResolvers(__flightRenderState);
			registerRenderer(__flightRenderState, SpriteKind, cast defaultGlSpriteRenderer);
			registerRenderer(__flightRenderState, ShapeKind, cast defaultGlShapeRenderer);
			registerRenderer(__flightRenderState, TextLabelKind, cast defaultGlTextLabelRenderer);
			registerRenderer(__flightRenderState, RichTextKind, cast defaultGlRichTextRenderer);
			#if lime_cairo
			var surfaceCreator = flight.Scene2DCairo.createCairoRenderSurfaceCreator();
			var shapeResolvers = createCanvasTextureResolvers(surfaceCreator);
			connectCanvasTextureResolverMisses(shapeResolvers, __flightRenderState);
			__registerFlightCanvasBitmapResolver(__flightHost, shapeResolvers);
			registerCanvasImageTextureResolver(shapeResolvers);
			registerCanvasShapeCommands(__flightRenderState, defaultCanvasShapeCommands);
			registerCanvasShapeCommands(__flightRenderState, defaultCanvasTextureShapeCommands);
			registerGlShapeRasterizer(__flightRenderState, createCanvasShapeRasterizer(shapeResolvers));
			#end
			registerGlShapeCommands(__flightRenderState, defaultGlShapeCommands);
			registerGlShapeCommands(__flightRenderState, defaultGlTextureShapeCommands);
			enableGlBlendModeSupport(__flightRenderState);
			enableGlRenderCache(__flightRenderState);
			registerGlBlurEffect(__flightRenderState);
			registerGlDropShadowEffect(__flightRenderState);
			registerGlOuterGlowEffect(__flightRenderState);
			registerGlInnerGlowEffect(__flightRenderState);
			registerGlInnerShadowEffect(__flightRenderState);
			__flightGlCacheState = createGlCacheState(__flightRenderState,
				(cast __flightRenderState : flight.types.GlRenderState).contextState,
				(cast __flightRenderState : flight.types.GlRenderState).pipeline);
			__flightGlTexturePool = createGlRenderTexturePool();
		}
	}

	@:noCompletion private static function __registerFlightCanvasBitmapResolver(host:FlightHost, resolvers:FlightCanvasTextureResolvers):Void
	{
		#if (lime_cairo && !js)
		registerCanvasTextureResolver(resolvers, BitmapTextureSourceKind, __resolveFlightCanvasBitmap);
		#else
		registerCanvasBitmapTextureResolver(cast host, resolvers);
		#end
	}

	#if (lime_cairo && !js)
	@:noCompletion private static function __resolveFlightCanvasBitmap(_resolvers:FlightCanvasTextureResolvers,
		texture:FlightTexture):Dynamic
	{
		var bitmap:FlightBitmapHandle = cast getTextureSource(texture);
		if (bitmap == null || bitmap.width <= 0 || bitmap.height <= 0) return null;

		var entry = __flightBitmapCanvases.get(bitmap);
		if (entry == null || entry.version != bitmap.version)
		{
			var canvas = entry == null ? new NativeScratchCanvas() : entry.canvas;
			canvas.width = Std.int(bitmap.width);
			canvas.height = Std.int(bitmap.height);
			var pixels = bitmap.data;
			if (bitmap.alphaType == cast "premultiplied")
			{
				pixels = new FlightUInt8ClampedArray(bitmap.data.length);
				FlightBitmap.unpremultiplyBitmapPixels(pixels, bitmap.data, bitmap.data.length);
			}
			canvas.nativeContext().putImageData({
				width: canvas.width,
				height: canvas.height,
				data: pixels
			}, 0, 0);
			entry = {canvas: canvas, version: bitmap.version};
			__flightBitmapCanvases.set(bitmap, entry);
		}
		return cast entry.canvas;
	}
	#end

	@:noCompletion private function __renderFlight(context:RenderContext):Void
	{
		if (stage == null) return;
		stage.__advanceFrame();
		__createFlightRenderState();
		if (__flightRenderState == null) { onRender.cancel(); return; }
		if (!__usingCanvas) __syncFlightGlRenderCaches(stage);
		stage.__renderBeforeDraw();
		if (!__usingCanvas) __refreshFlightGlCaches(stage);
		var hasStage3D = !__usingCanvas && __hasStage3DLayer();
		var stage3DNeedsFrame = hasStage3D || __stage3DRendered;
		__stage3DRendered = hasStage3D;
		if (!prepareScene2DRender(__flightRenderState, stage.__scene.root) && !stage3DNeedsFrame)
		{
			onRender.cancel();
			return;
		}
		if (__usingCanvas) __syncFlightCSSFilters(stage);

		if (__usingCanvas)
		{
			renderCanvasBackground(__flightRenderState);
			renderCanvasScene2D(__flightRenderState, stage.__scene.root);
		}
		else
		{
			__applyFlightGlEffects(stage);
			renderGlBackground(__flightRenderState);
			__renderStage3D(context);
			renderGlScene2D(__flightRenderState, stage.__scene.root);
			__restoreFlightGlCacheTargets(stage);
		}
	}

	private function __hasStage3DLayer():Bool
	{
		for (layer in stage.stage3Ds)
		{
			if (layer.context3D != null && layer.context3D.__frontBuffer() != null) return true;
		}
		return false;
	}

	private function __renderStage3D(context:RenderContext):Void
	{
		var gl = context.webgl;
		if (gl == null) return;
		for (layer in stage.stage3Ds)
		{
			var context3D = layer.context3D;
			if (!layer.visible || context3D == null) continue;
			var target = context3D.__frontBuffer();
			if (target == null) continue;
			var width = Std.int(target.width * context3D.__stagePresentationScale);
			var height = Std.int(target.height * context3D.__stagePresentationScale);
			var x = Std.int(layer.x * scale);
			var y = Std.int((this.height - layer.y) * scale) - height;
			withGlRenderState(__flightRenderState, function():Void {
				if (__stage3DProgram == null)
				{
					var glState:flight.types.GlRenderState = __flightRenderState;
					__stage3DProgram = compileGlFullscreenProgram(glState.gl,
						"#version 300 es\nprecision highp float;\nin vec2 v_texCoord;\nuniform sampler2D u_texture0;\nout vec4 fragColor;\n"
						+ "void main() { fragColor = texture(u_texture0, vec2(v_texCoord.x, 1.0 - v_texCoord.y)); }");
				}
				drawGlFullscreenPass(__flightRenderState, __stage3DProgram, [target.texture], null, function(_, _):Void {
					gl.viewport(x, y, width, height);
					gl.disable(gl.SCISSOR_TEST);
					gl.disable(gl.STENCIL_TEST);
					gl.colorMask(true, true, true, true);
					gl.blendEquation(gl.FUNC_ADD);
					gl.blendFunc(gl.ONE, gl.ZERO);
				});
			});
		}
	}

	@:noCompletion private function __syncFlightCSSFilters(obj:DisplayObject):Void
	{
		if (obj.__flightNode != null)
		{
			if (obj.__flightCSSFilter != null)
			{
				flight._Scene2DCanvas.setCanvasCssFilter(__flightRenderState, obj.__flightNode, obj.__flightCSSFilter);
				obj.__flightCSSFilterBound = true;
			}
			else if (obj.__flightCSSFilterBound)
			{
				flight._Scene2DCanvas.setCanvasCssFilter(__flightRenderState, obj.__flightNode, null);
				obj.__flightCSSFilterBound = false;
			}
		}
		if (obj.__children != null)
		{
			for (child in obj.__children)
				__syncFlightCSSFilters(child);
		}
	}

	@:noCompletion private function __syncFlightGlRenderCaches(obj:DisplayObject):Void
	{
		if (obj.__flightNode != null)
		{
			var needsCache = obj.cacheAsBitmap;
			if (needsCache && !obj.__flightRenderCacheBound)
			{
				if (obj.__flightRenderCache == null)
					obj.__flightRenderCache = createRenderCache();
				useRenderCache(__flightRenderState, obj.__flightNode, obj.__flightRenderCache);
				obj.__flightRenderCacheBound = true;
			}
			else if (!needsCache && obj.__flightRenderCacheBound)
			{
				flight._Render.setRenderProxyAdapter(__flightRenderState, obj.__flightNode, null);
				flight._Scene2DGl.releaseGlRenderCache(__flightRenderState, obj.__flightRenderCache);
				obj.__flightRenderCacheBound = false;
				if (obj.__flightEffectsScratchA != null)
				{
					destroyGlRenderTarget(__flightRenderState, obj.__flightEffectsScratchA);
					obj.__flightEffectsScratchA = null;
				}
				if (obj.__flightEffectsScratchB != null)
				{
					destroyGlRenderTarget(__flightRenderState, obj.__flightEffectsScratchB);
					obj.__flightEffectsScratchB = null;
				}
				obj.__flightOriginalCacheTarget = null;
			}
		}
		if (obj.__children != null)
		{
			for (child in obj.__children)
				__syncFlightGlRenderCaches(child);
		}
	}

	@:noCompletion private function __refreshFlightGlCaches(obj:DisplayObject):Void
	{
		if (obj.__children != null)
		{
			for (child in obj.__children)
				__refreshFlightGlCaches(child);
		}
		if (obj.__flightRenderCacheBound)
		{
			var padding:Float = 0;
			if (obj.__filters != null)
			{
				for (filter in obj.__filters)
				{
					var ext = filter.__leftExtension;
					if (filter.__rightExtension > ext) ext = filter.__rightExtension;
					if (filter.__topExtension > ext) ext = filter.__topExtension;
					if (filter.__bottomExtension > ext) ext = filter.__bottomExtension;
					if (ext > padding) padding = ext;
				}
			}
			var existing = flight._Scene2DGl.getGlRenderCacheTarget(__flightRenderState, obj.__flightRenderCache);
			var minW:Float = existing != null ? (cast existing : Dynamic).width : 1.0;
			var minH:Float = existing != null ? (cast existing : Dynamic).height : 1.0;
			refreshGlRenderCache(__flightRenderState, __flightGlCacheState, obj.__flightRenderCache, obj.__flightNode,
				{padding: padding, minWidth: minW, minHeight: minH});
		}
	}

	@:noCompletion private function __applyFlightGlEffects(obj:DisplayObject):Void
	{
		if (obj.__children != null)
		{
			for (child in obj.__children)
				__applyFlightGlEffects(child);
		}
		if (obj.__flightRenderCacheBound && obj.__filters != null)
		{
			var rawTarget = flight._Scene2DGl.getGlRenderCacheTarget(__flightRenderState, obj.__flightRenderCache);
			if (rawTarget != null)
			{
				var effects:Array<Dynamic> = [];
				for (filter in obj.__filters)
				{
					if (filter.__flightEffect != null)
						effects.push(filter.__flightEffect);
				}
				if (effects.length > 0)
				{
					var w:Float = rawTarget.width;
					var h:Float = rawTarget.height;
					var desc:Dynamic = {width: w, height: h};

					if (obj.__flightEffectsScratchA == null)
						obj.__flightEffectsScratchA = createGlRenderTarget(__flightRenderState, desc);
					else
						flight._RenderGl.resizeGlRenderTarget(__flightRenderState, obj.__flightEffectsScratchA, w, h);

					if (effects.length > 1)
					{
						if (obj.__flightEffectsScratchB == null)
							obj.__flightEffectsScratchB = createGlRenderTarget(__flightRenderState, desc);
						else
							flight._RenderGl.resizeGlRenderTarget(__flightRenderState, obj.__flightEffectsScratchB, w, h);
					}

					var pool = (cast __flightGlTexturePool : flight.types.GlRenderTexturePool).effectTargets;
					var current:Dynamic = rawTarget;

					withGlRenderState(__flightRenderState, function():Void {
						var i = 0;
						for (effect in effects)
						{
							var remaining = effects.length - i;
							var dest:Dynamic = (remaining % 2 == 1) ? obj.__flightEffectsScratchA : obj.__flightEffectsScratchB;
							var runner = flight._EffectsGl.getGlRenderEffectRunner(__flightRenderState, cast Reflect.field(effect, "kind"));
							if (runner != null)
							{
								flight._RenderGl.clearGlRenderTarget(__flightRenderState, dest);
								runner({
									state: __flightRenderState,
									source: current,
									dest: dest,
									pool: pool,
									sceneDepthTexture: null,
									sceneVelocityTexture: null
								}, effect);
								current = dest;
							}
							i++;
						}
					});

					if (current != rawTarget)
					{
						obj.__flightOriginalCacheTarget = rawTarget;
						var targets = flight._Scene2DGl.ensureTargets__glCache(__flightRenderState);
						targets.set(cast obj.__flightRenderCache, cast current);
					}
				}
			}
		}
	}

	@:noCompletion private function __restoreFlightGlCacheTargets(obj:DisplayObject):Void
	{
		if (obj.__flightOriginalCacheTarget != null)
		{
			var targets = flight._Scene2DGl.ensureTargets__glCache(__flightRenderState);
			targets.set(cast obj.__flightRenderCache, cast obj.__flightOriginalCacheTarget);
			obj.__flightOriginalCacheTarget = null;
		}
		if (obj.__children != null)
		{
			for (child in obj.__children)
				__restoreFlightGlCacheTargets(child);
		}
	}
	#end

	#if lime override #end
	public function focus():Void
	{
		#if lime
		super.focus();
		#elseif !flash
		if (__flightWindow != null) FlightApplication.focusWindow(cast __flightHost, __flightWindow);
		#end
	}

	#if lime override #end
	public function move(x:Int, y:Int):Void
	{
		#if lime
		super.move(x, y);
		#elseif !flash
		if (__flightWindow != null) FlightApplication.setWindowPosition(cast __flightHost, __flightWindow, x, y);
		#end
		#if !lime
		__x = x;
		__y = y;
		#end
	}

	#if lime override #end
	public function resize(width:Int, height:Int):Void
	{
		#if lime
		super.resize(width, height);
		#elseif !flash
		if (__flightWindow != null) FlightApplication.setWindowSize(cast __flightHost, __flightWindow, width, height);
		#end
		#if !lime
		__width = width;
		__height = height;
		#end
	}

	#if lime override #end
	public function close():Void
	{
		#if lime
		super.close();
		if (onClose.canceled)
		{
			return;
		}
		#end
		if (stage == null)
		{
			return;
		}
		#if !flash
		if (__flightWindow != null)
		{
			FlightApplication.closeWindow(cast __flightHost, __flightWindow);
			FlightApplication.disposeApplicationWindow(__flightWindow);
		}
		#end
		#if (!flash && lime)
		application.removeModule(stage);
		#end
		stage = null;
	}

	#if !lime
	@:noCompletion private function get_frameRate():Float return __flightWindow == null ? frameRate : __frameRate;
	@:noCompletion private function set_frameRate(value:Float):Float
	{
		frameRate = value;
		return __frameRate = value;
	}
	@:noCompletion private function get_fullscreen():Bool return __flightWindow == null ? fullscreen : __flightWindow.fullscreen;
	@:noCompletion private function set_fullscreen(value:Bool):Bool
	{
		fullscreen = value;
		__fullscreen = value;
		if (__flightWindow != null) FlightApplication.setWindowFullscreen(cast __flightHost, __flightWindow, value);
		return get_fullscreen();
	}
	@:noCompletion private function get_height():Int return __flightWindow == null ? height : Std.int(__flightWindow.height);
	@:noCompletion private function set_height(value:Int):Int
	{
		height = value;
		__height = value;
		if (__flightWindow != null) FlightApplication.setWindowSize(cast __flightHost, __flightWindow, get_width(), value);
		return get_height();
	}
	@:noCompletion private function get_scale():Float return __flightWindow == null ? scale : __flightWindow.devicePixelRatio;
	@:noCompletion private function set_scale(value:Float):Float
	{
		scale = value;
		__scale = value;
		if (__flightWindow != null) __flightWindow.devicePixelRatio = value;
		return value;
	}
	@:noCompletion private function get_textInputEnabled():Bool return __flightWindow == null ? textInputEnabled : __textInputEnabled;
	@:noCompletion private function set_textInputEnabled(value:Bool):Bool
	{
		textInputEnabled = value;
		return __textInputEnabled = value;
	}
	@:noCompletion private function get_width():Int return __flightWindow == null ? width : Std.int(__flightWindow.width);
	@:noCompletion private function set_width(value:Int):Int
	{
		width = value;
		__width = value;
		if (__flightWindow != null) FlightApplication.setWindowSize(cast __flightHost, __flightWindow, value, get_height());
		return get_width();
	}
	@:noCompletion private function get_x():Int return __flightWindow == null ? x : Std.int(__flightWindow.x);
	@:noCompletion private function set_x(value:Int):Int
	{
		x = value;
		move(value, y);
		return x;
	}
	@:noCompletion private function get_y():Int return __flightWindow == null ? y : Std.int(__flightWindow.y);
	@:noCompletion private function set_y(value:Int):Int
	{
		y = value;
		move(x, value);
		return y;
	}
	@:noCompletion private function get_title():String return __flightWindow == null ? title : __flightWindow.title;
	@:noCompletion private function set_title(value:String):String
	{
		title = value;
		__title = value;
		if (__flightWindow != null) FlightApplication.setWindowTitle(cast __flightHost, __flightWindow, value);
		return get_title();
	}
	@:noCompletion private function get_visible():Bool return __flightWindow == null ? visible : __flightWindow.visible;
	@:noCompletion private function set_visible(value:Bool):Bool
	{
		visible = value;
		__visible = value;
		if (__flightWindow != null)
		{
			if (value) FlightApplication.showWindow(cast __flightHost, __flightWindow); else FlightApplication.hideWindow(cast __flightHost, __flightWindow);
		}
		return get_visible();
	}
	@:noCompletion private function get_minimized():Bool return __flightWindow == null ? minimized : __flightWindow.minimized;
	@:noCompletion private function set_minimized(value:Bool):Bool
	{
		minimized = value;
		__minimized = value;
		if (value) __maximized = false;
		if (__flightWindow == null) return value;
		if (value)
		{
			__flightWindow.maximized = false;
			FlightApplication.minimizeWindow(cast __flightHost, __flightWindow);
		}
		else if (__flightWindow.minimized)
		{
			FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		}
		return __flightWindow.minimized;
	}
	@:noCompletion private function get_maximized():Bool return __flightWindow == null ? maximized : __flightWindow.maximized;
	@:noCompletion private function set_maximized(value:Bool):Bool
	{
		maximized = value;
		__maximized = value;
		if (value) __minimized = false;
		if (__flightWindow == null) return value;
		if (value)
		{
			__flightWindow.minimized = false;
			FlightApplication.maximizeWindow(cast __flightHost, __flightWindow);
		}
		else if (__flightWindow.maximized)
		{
			FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		}
		return __flightWindow.maximized;
	}
	#end
}
