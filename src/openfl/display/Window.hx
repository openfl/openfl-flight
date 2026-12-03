package openfl.display;

#if !flash
#if openfl_flight_web
import flight.esm.App as FlightApplication;
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.Signals as FlightSignals;
import flight.esm.types.app.Types.AppWindow as FlightApplicationWindow;
import flight.esm.types.input.Types.InputPointerData;
import js.Browser;
import js.html.CanvasElement;
import openfl.display._internal.FlightWebRenderEvents;
import openfl.display._internal.FlightWebTextInput;
import openfl.display._internal.FlightWebWindow;
import openfl.events.KeyboardEvent;
import openfl.ui.MouseCursor;
#else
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
@:access(openfl.display.InteractiveObject)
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
	#if openfl_flight_web
	private var __webWindow:FlightWebWindow;
	private var __webTextInput:FlightWebTextInput;
	private var __webCursor:flight.esm.types.interaction.Types.CursorBackend;
	private var __ownsWebCanvas:Bool;
	#else
	@:noCompletion private var __flightHost:FlightHost;
	#end
	@:noCompletion private var __flightRenderState:Dynamic;
	#if lime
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
		#if openfl_flight_web
		__openWebWindow(normalizedAttributes);
		#else
		__flightHost = openfl.display.Application.__getFlightHost(cast application);
		__flightWindow = FlightApplication.createApplicationWindow();
		#end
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

		#if !openfl_flight_web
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
		#end

		#if (!flash && !macro)
		#if (commonjs || (openfljs && openfl_flight_web))
		stage = Reflect.field(normalizedAttributes, "stage");
		if (stage != null) stage.window = this;
		else
		#end
		{
			var contextAttributes:Dynamic = Reflect.field(normalizedAttributes, "context");
			stage = new Stage(this,
				contextAttributes != null && Reflect.hasField(contextAttributes, "background") ? Reflect.field(contextAttributes, "background") : 0xFFFFFF);
		}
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
		#elseif openfl_flight_web
		__startWebWindow();
		#end
		#else
		// TODO (Flight): attach the Flash display root when that backend exists.
		stage = null;
		#end
	}

	#if openfl_flight_web
	private function __openWebWindow(attributes:Dynamic):Void
	{
		var element:js.html.Element = Reflect.field(attributes, "element");
		__ownsWebCanvas = !Std.isOfType(element, CanvasElement);
		var canvas:CanvasElement;
		if (__ownsWebCanvas)
		{
			canvas = Browser.document.createCanvasElement();
			(element == null ? Browser.document.body : element).appendChild(canvas);
		}
		else canvas = cast element;
		var width:Int = Reflect.hasField(attributes, "width") ? Reflect.field(attributes, "width") : 0;
		var height:Int = Reflect.hasField(attributes, "height") ? Reflect.field(attributes, "height") : 0;
		if (width <= 0) width = element == null ? Browser.window.innerWidth : element.clientWidth;
		if (height <= 0) height = element == null ? Browser.window.innerHeight : element.clientHeight;
		var pixelRatio = Reflect.field(attributes, "allowHighDPI") == true ? Browser.window.devicePixelRatio : 1.0;
		var mode:String = Reflect.field(attributes, "renderer");
		if (mode == null)
		{
			var contextAttributes = Reflect.field(attributes, "context");
			if (contextAttributes != null) mode = Reflect.field(contextAttributes, "type");
		}
		var domElement:js.html.Element = null;
		if (mode == "dom")
		{
			domElement = Browser.document.createDivElement();
			var parent = canvas.parentElement;
			if (parent == null) throw new haxe.Exception("DOM rendering requires a container for the Stage.");
			if (Browser.window.getComputedStyle(parent).position == "static") parent.style.position = "relative";
			domElement.style.cssText = "position:absolute;left:0;top:0;overflow:hidden;pointer-events:none;";
			parent.insertBefore(domElement, canvas);
			canvas.style.position = "relative";
		}
		try
		{
			__webWindow = new FlightWebWindow(canvas, width, height, pixelRatio, __title, mode, domElement);
		}
		catch (error:Dynamic)
		{
			if (__ownsWebCanvas) canvas.remove();
			if (domElement != null) domElement.remove();
			throw error;
		}
		__flightWindow = __webWindow.window;
		context = __webWindow.frame.context;
		__webCursor = FlightHostWeb.allocateWebCursorBackend(canvas);
		__frameRate = Reflect.hasField(attributes, "frameRate") ? Reflect.field(attributes, "frameRate") : 60.0;
		canvas.tabIndex = 0;
	}

	private function __startWebWindow():Void
	{
		FlightWebRenderEvents.install(__webWindow.frame, stage);
		var canvas = __webWindow.canvas;
		var input = __webWindow.input;
		var element:js.html.Element = Reflect.field(__attributes, "element");
		if (__flightWindow.resizable && element != null && element != canvas)
			__webWindow.fitTo(element, Reflect.field(__attributes, "allowHighDPI") == true);
		FlightSignals.connectSignal(__flightWindow.onResize, cast function():Void {
			if (stage != null) stage.__resize();
		});
		FlightSignals.connectSignal(input.onPointerDown, event -> __onWebPointer(event, 1));
		FlightSignals.connectSignal(input.onPointerUp, event -> __onWebPointer(event, 2));
		FlightSignals.connectSignal(input.onPointerMove, event -> __onWebPointer(event, 0));
		FlightSignals.connectSignal(input.onWheel, __onWebWheel);
		__webTextInput = new FlightWebTextInput(input, __webWindow.inputSource, canvas,
			(down, charCode, keyCode, location, control, alt, shift, command) -> {
				var currentStage = stage;
				if (currentStage == null) return false;
				var type = down ? KeyboardEvent.KEY_DOWN : KeyboardEvent.KEY_UP;
				return currentStage.__dispatchKey(type, charCode, keyCode, location, control, alt, shift, command).isDefaultPrevented()
					|| currentStage.__cancelKeySignal;
			}, text -> {
				if (stage != null && stage.focus != null) stage.focus.__insertFlightText(text);
				FlightSignals.emitSignal(cast onTextInput, text);
			}, data -> stage != null && stage.focus != null && stage.focus.__editFlightText(data));
		canvas.addEventListener("focus", __onWebFocus);
		canvas.addEventListener("blur", __onWebBlur);
		canvas.addEventListener("pointerleave", __onWebLeave);
		canvas.addEventListener("contextmenu", __onWebContextMenu);
		FlightApplication.attachWindowFullscreen(FlightHostWeb.webHostFullscreen, __flightWindow);
		FlightSignals.connectSignal(__flightWindow.onClose, cast __onWebClose);
		__webWindow.start(__onWebFrame, __frameRate);
	}

	private function __onWebFocus(_:js.html.Event):Void if (stage != null) stage.__windowFocusIn();
	private function __onWebBlur(_:js.html.Event):Void if (stage != null) stage.__windowFocusOut();
	private function __onWebLeave(_:js.html.Event):Void if (stage != null) stage.__onWindowLeave();
	private function __onWebContextMenu(event:js.html.Event):Void
	{
		if (stage != null && !stage.showDefaultContextMenu) event.preventDefault();
	}

	private function __setWebCursor(value:MouseCursor):Void
	{
		__webCursor.setCursor(switch (value)
		{
			case null: "none";
			case MouseCursor.BUTTON: "pointer";
			case MouseCursor.HAND: "move";
			case MouseCursor.IBEAM: "text";
			case "crosshair", "wait": (value : String);
			case "resize_nesw": "nesw-resize";
			case "resize_ns": "ns-resize";
			case "resize_nwse": "nwse-resize";
			case "resize_we": "ew-resize";
			case "waitarrow": "progress";
			default: "default";
		});
	}

	private function __onWebClose():Void
	{
		__webTextInput.dispose();
		__webTextInput = null;
		var canvas = __webWindow.canvas;
		canvas.removeEventListener("focus", __onWebFocus);
		canvas.removeEventListener("blur", __onWebBlur);
		canvas.removeEventListener("pointerleave", __onWebLeave);
		canvas.removeEventListener("contextmenu", __onWebContextMenu);
		for (layer in stage.stage3Ds)
		{
			if (layer.context3D != null) layer.context3D.dispose(false);
		}
		if (__ownsWebCanvas) canvas.remove();
		if (stage != null && openfl.Lib.current.parent == stage) stage.removeChild(openfl.Lib.current);
		if (application.window == this) application.window = null;
		stage = null;
		context = null;
	}

	private function __onWebPointer(event:InputPointerData, action:Int):Void
	{
		var currentStage = stage;
		if (currentStage == null || event.pointerType != "mouse") return;
		var canvas = __webWindow.canvas;
		var bounds = canvas.getBoundingClientRect();
		if (bounds.width == 0 || bounds.height == 0) return;
		var x = (event.x - bounds.left) * canvas.width / bounds.width;
		var y = (event.y - bounds.top) * canvas.height / bounds.height;
		if (action != 0)
		{
			currentStage.__dispatchPendingMouseEvent();
			if (stage != currentStage) return;
		}
		currentStage.__setMouseModifiers(event.ctrlKey, event.altKey, event.shiftKey, event.metaKey);
		if (action == 0) currentStage.__queueMouseMove(x, y);
		else currentStage.__onMouseButton(x, y, Std.int(event.button), action == 1, 1);
	}

	private function __onWebWheel(event:InputPointerData):Void
	{
		var currentStage = stage;
		if (currentStage == null) return;
		currentStage.__dispatchPendingMouseEvent();
		if (stage != currentStage) return;
		currentStage.__setMouseModifiers(event.ctrlKey, event.altKey, event.shiftKey, event.metaKey);
		var delta = event.wheelMode == "pixels" ? -event.deltaY * scale : -event.deltaY;
		if (currentStage.__onMouseWheel(delta).isDefaultPrevented()) __webWindow.cancelWheelDefault();
	}

	private function __onWebFrame(delta:Int):Void
	{
		var currentStage = stage;
		if (currentStage == null) return;
		currentStage.__deltaTime = delta;
		currentStage.__dispatchPendingMouseEvent();
		if (stage != currentStage) return;
		currentStage.__advanceFrame();
		if (stage != currentStage) return;
		currentStage.__renderBeforeDraw();
		if (stage != currentStage) return;
		var transform = currentStage.__displayMatrix;
		__webWindow.frame.render(currentStage.__flightNode, currentStage.color, __renderStage3D, cast transform, currentStage);
		FlightSignals.emitSignal(cast onRender, context);
	}
	#end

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
			if (context.webgl != null) __renderStage3D();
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

	#end

	#if (openfl_flight_web || (lime && !flash))
	private function __renderStage3D():Void
	{
		for (layer in stage.stage3Ds)
		{
			var context3D = layer.context3D;
			if (!layer.visible || context3D == null) continue;
			var target = context3D.__frontBuffer();
			if (target == null) continue;
			var width = Std.int(target.width * context3D.__stagePresentationScale);
			var height = Std.int(target.height * context3D.__stagePresentationScale);
			var x = Std.int(layer.x * scale);
			var top = #if openfl_flight_web __webWindow.canvas.height - layer.y * scale #else (this.height - layer.y) * scale #end;
			var y = Std.int(top) - height;
			context3D.__stageBuffers.composite(x, y, width, height);
		}
	}
	#end

	#if (lime && !flash)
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
		#elseif openfl_flight_web
		if (stage != null) __webWindow.canvas.focus();
		#elseif !flash
		if (__flightWindow != null) FlightApplication.focusWindow(cast __flightHost, __flightWindow);
		#end
	}

	#if lime override #end
	public function move(x:Int, y:Int):Void
	{
		#if lime
		super.move(x, y);
		#elseif openfl_flight_web
		if (stage != null) FlightApplication.setWindowPosition(FlightHostWeb.webHostWindowGeometry, __flightWindow, x, y);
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
		#elseif openfl_flight_web
		if (stage != null && (this.width != width || this.height != height))
		{
			__webWindow.resize(width, height);
			FlightSignals.emitSignal(cast onResize, null);
		}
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
		#if openfl_flight_web
		__webWindow.close();
		return;
		#elseif !flash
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
		#if openfl_flight_web
		if (stage != null && __frameRate != value) __webWindow.start(__onWebFrame, value);
		#end
		return __frameRate = value;
	}
	@:noCompletion private function get_fullscreen():Bool return __flightWindow == null ? fullscreen : __flightWindow.fullscreen;
	@:noCompletion private function set_fullscreen(value:Bool):Bool
	{
		fullscreen = value;
		__fullscreen = value;
		#if openfl_flight_web
		if (stage != null) FlightApplication.setWindowFullscreen(FlightHostWeb.webHostWindowFullscreen, __flightWindow, value);
		#else
		if (__flightWindow != null) FlightApplication.setWindowFullscreen(cast __flightHost, __flightWindow, value);
		#end
		return get_fullscreen();
	}
	@:noCompletion private function get_height():Int return __flightWindow == null ? height : Std.int(__flightWindow.height);
	@:noCompletion private function set_height(value:Int):Int
	{
		height = value;
		__height = value;
		#if openfl_flight_web
		resize(get_width(), value);
		#else
		if (__flightWindow != null) FlightApplication.setWindowSize(cast __flightHost, __flightWindow, get_width(), value);
		#end
		return get_height();
	}
	@:noCompletion private function get_scale():Float return __flightWindow == null ? scale : __flightWindow.devicePixelRatio;
	@:noCompletion private function set_scale(value:Float):Float
	{
		scale = value;
		__scale = value;
		#if openfl_flight_web
		if (stage != null)
		{
			__flightWindow.devicePixelRatio = value;
			__webWindow.resize(get_width(), get_height());
			stage.__resize();
		}
		#else
		if (__flightWindow != null) __flightWindow.devicePixelRatio = value;
		#end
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
		#if openfl_flight_web
		resize(value, get_height());
		#else
		if (__flightWindow != null) FlightApplication.setWindowSize(cast __flightHost, __flightWindow, value, get_height());
		#end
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
		#if openfl_flight_web
		if (stage != null) FlightApplication.setWindowTitle(FlightHostWeb.webHostWindowAppearance, __flightWindow, value);
		#else
		if (__flightWindow != null) FlightApplication.setWindowTitle(cast __flightHost, __flightWindow, value);
		#end
		return get_title();
	}
	@:noCompletion private function get_visible():Bool return __flightWindow == null ? visible : __flightWindow.visible;
	@:noCompletion private function set_visible(value:Bool):Bool
	{
		visible = value;
		__visible = value;
		#if openfl_flight_web
		if (stage != null)
		{
			__flightWindow.visible = value;
			__webWindow.canvas.hidden = !value;
		}
		#else
		if (__flightWindow != null)
		{
			if (value) FlightApplication.showWindow(cast __flightHost, __flightWindow); else FlightApplication.hideWindow(cast __flightHost, __flightWindow);
		}
		#end
		return get_visible();
	}
	@:noCompletion private function get_minimized():Bool return __flightWindow == null ? minimized : __flightWindow.minimized;
	@:noCompletion private function set_minimized(value:Bool):Bool
	{
		minimized = value;
		__minimized = value;
		if (value) __maximized = false;
		if (__flightWindow == null) return value;
		#if !openfl_flight_web
		if (value)
		{
			__flightWindow.maximized = false;
			FlightApplication.minimizeWindow(cast __flightHost, __flightWindow);
		}
		else if (__flightWindow.minimized)
		{
			FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		}
		#end
		return __flightWindow.minimized;
	}
	@:noCompletion private function get_maximized():Bool return __flightWindow == null ? maximized : __flightWindow.maximized;
	@:noCompletion private function set_maximized(value:Bool):Bool
	{
		maximized = value;
		__maximized = value;
		if (value) __minimized = false;
		if (__flightWindow == null) return value;
		#if !openfl_flight_web
		if (value)
		{
			__flightWindow.minimized = false;
			FlightApplication.maximizeWindow(cast __flightHost, __flightWindow);
		}
		else if (__flightWindow.maximized)
		{
			FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		}
		#end
		return __flightWindow.maximized;
	}
	#end
}
