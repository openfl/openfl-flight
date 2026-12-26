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
import openfl.display._internal.FlightWebFrame;
import openfl.display._internal.FlightWebRenderEvents;
import openfl.display._internal.FlightWebTextInput;
import openfl.display._internal.FlightWebWindow;
import openfl.events.KeyboardEvent;
import openfl.ui.MouseCursor;
#elseif openfl_flight_native_host
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import lime._internal.flight.FlightDesktopPointerInput.FlightDesktopPointerEvent;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
import lime._internal.flight.WindowHost.WindowPlacement;
import openfl.display3D._internal.NativeStage3DGL;
import openfl.events.Event;
import openfl.ui.MouseCursor;
#if openfl_flight_desktop_keyboard
import lime._internal.flight.FlightDesktopKeyboardInput.FlightDesktopKey;
import lime._internal.flight.FlightDesktopKeyboardInput.FlightDesktopKeyboardEvent;
import openfl.events.KeyboardEvent;
#end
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
#if ((!lime_flight && lime) && !openfl_flight_native_host)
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
@:access(openfl.display.Stage3D)
#if openfl_flight_native_host
@:access(openfl.display.NativeWindow)
@:access(openfl.ui.Keyboard)
#end
@:access(openfl.display3D.Context3D)
@SuppressWarnings("checkstyle:FieldDocComment")
class Window #if ((!lime_flight && lime) && !openfl_flight_native_host) extends LimeWindow #end
{
	#if (!(!lime_flight && lime) || openfl_flight_native_host)
	public var application(default, null):Application;
	#if (openfl_flight_web || openfl_flight_native_host)
	public var context(get, never):lime._internal.flight.HostRenderContext.WindowRenderContext;
	private var __renderContext:lime._internal.flight.HostRenderContext;
	private inline function get_context():lime._internal.flight.HostRenderContext.WindowRenderContext return __renderContext?.publicView();
	#else
	@SuppressWarnings("checkstyle:Dynamic") public var context:Dynamic;
	#end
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
	#if (openfl_flight_web || openfl_flight_native_host)
	public var onKeyDown:lime.app.Event<lime.ui.KeyCode->lime.ui.KeyModifier->Void>;
	public var onKeyUp:lime.app.Event<lime.ui.KeyCode->lime.ui.KeyModifier->Void>;
	#else
	@SuppressWarnings("checkstyle:Dynamic") public var onKeyDown:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onKeyUp:Dynamic;
	#end
	@SuppressWarnings("checkstyle:Dynamic") public var onLeave:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseDown:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseMove:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseMoveRelative:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseUp:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onMouseWheel:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onRender:Dynamic;
	@SuppressWarnings("checkstyle:Dynamic") public var onTextEdit:Dynamic;
	#if (openfl_flight_web && lime_flight)
	public var onTextInput(default, null) = new lime.app.Event<String->Void>();
	#else
	@SuppressWarnings("checkstyle:Dynamic") public var onTextInput:Dynamic;
	#end
	@SuppressWarnings("checkstyle:Dynamic") private var __attributes:Dynamic;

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
	#if (openfl_flight_web || openfl_flight_native_host)
	private var __sharedWindow:lime._internal.flight.WindowHost;
	private var __closing = false;
	private var __drawingStage = false;
	private final __pointerClicks:Map<Int, {x:Float, y:Float, timeStamp:Float, count:Int}> = [];
	#end
	#if openfl_flight_web
	private var __webWindow:FlightWebWindow;
	#if lime_flight
	@:noCompletion private var __backend(get, never):lime._internal.flight.WindowHost.WindowOperations;

	private inline function get___backend():lime._internal.flight.WindowHost.WindowOperations
		return __sharedWindow.operations;
	#end
	private var __webTextInput:FlightWebTextInput;
	private var __webCursor:flight.esm.types.interaction.Types.CursorBackend;
	private var __ownsWebCanvas:Bool;
	private var __webPrimaryContact:Null<Int>;
	#elseif openfl_flight_native_host
	private var __desktopHost:FlightDesktopHost;
	#if openfl_flight_desktop_context_loss
	private var __desktopContextLost:lime.app.Event<Void->Void>;
	private var __desktopContextRestored:lime.app.Event<lime._internal.flight.HostRenderContext->Void>;
	private var __desktopRestoreAfter:Null<Float>;
	private var __desktopContextAttributes:lime.graphics.RenderContextAttributes;
	#end
	#if openfl_flight_desktop_render_events
	private final __desktopRenderEvents = new haxe.ds.IntMap<DisplayObject>();
	#end
	private var __desktopLastFrame:Null<Float>;
	private var __desktopNextFrame:Float = 0;
	private final __desktopPressedSinceFrame:Map<Int, Bool> = [];
	private var __desktopRequestedX:Null<Int>;
	private var __desktopRequestedY:Null<Int>;
	private var __desktopRequestedWidth:Null<Int>;
	private var __desktopRequestedHeight:Null<Int>;
	@:noCompletion public var __desktopStage3DRender:Void->Void;
	#if openfl_flight_desktop_keyboard
	private var __suppressDesktopText:Bool;
	#end
	private var __desktopRequestedFullscreen = false;
	private var __closeAfterDesktopDraw = false;
	#else
	@:noCompletion private var __flightHost:FlightHost;
	#end
	@:noCompletion private var __flightRenderState:Dynamic;
	#if ((!lime_flight && lime) && !openfl_flight_native_host)
	private var __stage3DRendered:Bool;
	#end
	@:noCompletion private var __flightGlCacheState:Dynamic;
	@:noCompletion private var __flightGlTexturePool:Dynamic;
	#if !openfl_flight_native_host
	@:noCompletion private var __flightWindow:FlightApplicationWindow;
	#end
	@:noCompletion private var __usingCanvas:Bool;
	#if (lime_cairo && !js && !openfl_flight_native_host)
	@:noCompletion private static final __flightBitmapCanvases:ObjectMap<FlightBitmapHandle,
		{canvas:NativeScratchCanvas, version:Float}> = new ObjectMap();
	#end
	#end

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function new(application:Application, attributes:#if ((!lime_flight && lime) && !openfl_flight_native_host) WindowAttributes #else Dynamic #end)
	{
		var normalizedAttributes:Dynamic = attributes == null ? {} : attributes;
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		super(application, attributes);
		#else
		this.application = application;
		__attributes = normalizedAttributes;
		#if !(openfl_flight_web || openfl_flight_native_host)
		context = Reflect.hasField(normalizedAttributes, "context") ? Reflect.field(normalizedAttributes, "context") : null;
		#end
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
		#if openfl_flight_native_host
		__openDesktopWindow(normalizedAttributes);
		#else
		#if openfl_flight_web
		__openWebWindow(normalizedAttributes);
		#else
		__flightHost = openfl.display.Application.__getFlightHost(cast application);
		__flightWindow = FlightApplication.createApplicationWindow();
		#end
		#if (!lime_flight && lime)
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
		#if !openfl_flight_web
		onKeyDown = FlightSignals.createSignal();
		onKeyUp = FlightSignals.createSignal();
		#end
		onLeave = FlightSignals.createSignal();
		#if !openfl_flight_web
		onMouseDown = FlightSignals.createSignal();
		onMouseMove = FlightSignals.createSignal();
		onMouseUp = FlightSignals.createSignal();
		#end
		onMouseMoveRelative = FlightSignals.createSignal();
		onMouseWheel = FlightSignals.createSignal();
		onRender = FlightSignals.createSignal();
		onTextEdit = FlightSignals.createSignal();
		#if !(openfl_flight_web && lime_flight)
		onTextInput = FlightSignals.createSignal();
		#end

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
		#end

		#if (!flash && !macro)
		#if openfl_flight_native_host
		try
		{
		#end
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

		stage.__setLogicalSize(width, height);

		if (Reflect.hasField(normalizedAttributes, "resizable") && !Reflect.field(normalizedAttributes, "resizable"))
		{
			stage.scaleMode = StageScaleMode.SHOW_ALL;
		}

		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		application.addModule(stage);
		#elseif openfl_flight_web
		__startWebWindow();
		#elseif openfl_flight_native_host
			__desktopHost.input.subscribePointer(__onDesktopPointer);
			__desktopHost.input.events.subscribeFocus(__onDesktopFocus);
			__sharedWindow = __makeSharedWindow(__desktopHost.input.events);
			stage.__refreshMouseCursor();
			__desktopHost.input.window = __sharedWindow;
			#if openfl_flight_desktop_window
			__desktopHost.listenForCloseRequests(() -> stage?.nativeWindow?.__desktopCanClose() ?? true);
			#end
			#if openfl_flight_desktop_keyboard
			__desktopHost.input.subscribeKeyboard(__onDesktopKeyboard);
			#end
		}
		catch (error:Dynamic)
		{
			__closeDesktopWindow();
			throw error;
		}
		#end
		#else
		// TODO (Flight): attach the Flash display root when that backend exists.
		stage = null;
		#end
		#if (openfl_flight_web || openfl_flight_native_host)
		final mouseMove = new lime.app.Event<Float->Float->Void>();
		final mouseDown = new lime.app.Event<Float->Float->Int->Void>();
		final mouseUp = new lime.app.Event<Float->Float->Int->Void>();
		mouseMove.add((x, y) -> {
			if (!__publishingWindowMouse) stage?.__queueMouseMove(x * scale, y * scale);
		});
		mouseDown.add((x, y, button) -> __onExplicitMouseButton(x, y, button, true));
		mouseUp.add((x, y, button) -> __onExplicitMouseButton(x, y, button, false));
		onMouseMove = mouseMove;
		onMouseDown = mouseDown;
		onMouseUp = mouseUp;
		application.onUpdate.add(__onApplicationUpdate);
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
		final contextAttributes:lime.graphics.RenderContextAttributes = Reflect.field(attributes, "context");
		var mode:String = Reflect.field(attributes, "renderer");
		if (mode == null && contextAttributes != null) mode = contextAttributes.type;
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
			__webWindow = new FlightWebWindow(canvas, width, height, pixelRatio, __title, mode, domElement, contextAttributes);
		}
		catch (error:Dynamic)
		{
			if (__ownsWebCanvas) canvas.remove();
			if (domElement != null) domElement.remove();
			throw error;
		}
		__flightWindow = __webWindow.window;
		__renderContext = __webWindow.renderContext;
		__webCursor = FlightHostWeb.allocateWebCursorBackend(canvas);
		__frameRate = Reflect.hasField(attributes, "frameRate") ? Reflect.field(attributes, "frameRate") : 60.0;
		canvas.tabIndex = 0;
	}

	private function __startWebWindow():Void
	{
		FlightWebRenderEvents.install(__webWindow.frame, stage);
		var canvas = __webWindow.canvas;
		var input = __webWindow.input.manager;
		var element:js.html.Element = Reflect.field(__attributes, "element");
		if (__flightWindow.resizable && element != null && element != canvas)
			__webWindow.fitTo(element, Reflect.field(__attributes, "allowHighDPI") == true);
		// A window of width 0 and height 0 on no element fills the page, and follows the browser's resizes as Lime's
		// HTML5 window does
		else if (element == null && (Reflect.field(__attributes, "width") ?? 0) == 0 && (Reflect.field(__attributes, "height") ?? 0) == 0)
			__webWindow.fitToPage(Reflect.field(__attributes, "allowHighDPI") == true);
		__sharedWindow = __makeSharedWindow(__webWindow.input.events);
		__webWindow.input.window = __sharedWindow;
		FlightSignals.connectSignal(__flightWindow.onResize, cast function():Void {
			if (stage != null)
			{
				stage.__resize();
				__sharedWindow.resized.dispatch(__windowMetrics());
			}
		});
		FlightSignals.connectSignal(input.onPointerDown, event -> __onWebPointer(event, 1));
		FlightSignals.connectSignal(input.onPointerUp, event -> __onWebPointer(event, 2));
		FlightSignals.connectSignal(input.onPointerMove, event -> __onWebPointer(event, 0));
		FlightSignals.connectSignal(input.onPointerCancel, event -> __onWebPointer(event, 3));
		FlightSignals.connectSignal(input.onWheel, __onWebWheel);
		__webTextInput = new FlightWebTextInput(__webWindow.input,
			(down, charCode, keyCode, location, control, alt, shift, command) -> {
				var currentStage = stage;
				if (currentStage == null) return false;
				currentStage.__dispatchPendingMouseEvent();
				if (stage != currentStage) return false;
				var type = down ? KeyboardEvent.KEY_DOWN : KeyboardEvent.KEY_UP;
				return currentStage.__dispatchKey(type, charCode, keyCode, location, control, alt, shift, command).isDefaultPrevented()
					|| currentStage.__cancelKeySignal;
			}, text -> {
				__dispatchCommittedWindowText(text);
				#if lime_flight
				onTextInput.dispatch(text);
				#else
				FlightSignals.emitSignal(cast onTextInput, text);
				#end
			}, data -> stage != null && stage.focus != null && stage.focus.__editFlightText(data),
			(down, data) -> __publishWindowKey(down, Std.int(data.keyCode), data.ctrlKey, data.altKey, data.shiftKey, data.metaKey));
		__webWindow.input.events.subscribeFocus(__onWebFocus);
		canvas.addEventListener("pointerleave", __onWebLeave);
		canvas.addEventListener("contextmenu", __onWebContextMenu);
		if (__webWindow.frame.context != null)
		{
			canvas.addEventListener("webglcontextlost", __onWebContextLost);
			canvas.addEventListener("webglcontextrestored", __onWebContextRestored);
		}
		__webWindow.observeElementFullscreen(canvas.ownerDocument.documentElement, value -> {
			__flightWindow.fullscreen = value;
			FlightSignals.emitSignal(cast __flightWindow.onFullscreenChanged, null);
			__sharedWindow.fullscreenChanged.dispatch(value);
		});
		__webWindow.input.events.subscribeClose(__onWebClose);
		__webWindow.start(__onWebFrame, __frameRate);
	}

	private function __onWebFocus(active:Bool):Void
	{
		// The Stage receives its close-specific deactivation from __onWebClose.
		if (__webWindow.input.events.closed) return;
		if (active)
		{
			if (stage != null) stage.__windowFocusIn();
		}
		else
		{
			__pointerClicks.clear();
			final current = stage;
			if (current != null)
			{
				if (__webPrimaryContact != null)
				{
					__webPrimaryContact = null;
					current.__cancelPointer();
				}
				if (stage == current) current.__windowFocusOut();
			}
		}
	}
	private function __onWebLeave(_:js.html.Event):Void if (stage != null) stage.__onWindowLeave();
	private function __onWebContextMenu(event:js.html.Event):Void
	{
		if (stage != null && !stage.showDefaultContextMenu) event.preventDefault();
	}

	private function __openWebStage3DFrame():FlightWebFrame
	{
		final frame = __webWindow.frame;
		if (frame.context == null && frame.enableDomStage3D())
		{
			__webWindow.canvas.addEventListener("webglcontextlost", __onWebContextLost);
			__webWindow.canvas.addEventListener("webglcontextrestored", __onWebContextRestored);
		}
		return frame;
	}

	private function __onWebContextLost(event:js.html.Event):Void
	{
		if (stage == null || __closing) return;
		event.preventDefault();
		for (layer in stage.stage3Ds) layer.__lostContext();
		__webWindow.frame.loseContext();
		if (__webWindow.renderContext.type == DOM) return;
		__renderContext = null;
		FlightSignals.emitSignal(cast onRenderContextLost, null);
		__sharedWindow.renderContextChanged.dispatch(null);
	}

	private function __onWebContextRestored(_:js.html.Event):Void
	{
		final current = stage;
		if (current == null || __closing) return;
		__webWindow.frame.restoreContext();
		final dom = __webWindow.renderContext.type == DOM;
		if (!dom)
		{
			__renderContext = __webWindow.renderContext;
			FlightWebRenderEvents.install(__webWindow.frame, current);
		}
		for (layer in current.stage3Ds)
		{
			layer.__restoreContext();
			if (stage != current || __closing) return;
		}
		if (dom) return;
		FlightSignals.emitSignal(cast onRenderContextRestored, context);
		__sharedWindow.renderContextChanged.dispatch(__renderContext);
	}

	private function __onWebClose():Void
	{
		final current = stage;
		if (__closing || current == null) return;
		__closing = true;
		__webTextInput.dispose();
		__webTextInput = null;
		var canvas = __webWindow.canvas;
		canvas.removeEventListener("pointerleave", __onWebLeave);
		canvas.removeEventListener("contextmenu", __onWebContextMenu);
		canvas.removeEventListener("webglcontextlost", __onWebContextLost);
		canvas.removeEventListener("webglcontextrestored", __onWebContextRestored);
		for (layer in current.stage3Ds)
		{
			if (layer.context3D != null) layer.context3D.dispose(false);
		}
		final closeError = __deactivateClosingStage(current);
		if (__ownsWebCanvas) canvas.remove();
		if (openfl.Lib.current.parent == current) current.removeChild(openfl.Lib.current);
		application.onUpdate.remove(__onApplicationUpdate);
		if (application.window == this) application.window = null;
		stage = null;
		__renderContext = null;
		if (closeError != null) throw closeError;
	}

	private function __onWebPointer(event:InputPointerData, action:Int):Void
	{
		final currentStage = stage;
		if (currentStage == null || __closing) return;
		final direct = event.pointerType == "touch" || event.pointerType == "pen";
		if (!direct && event.pointerType != "mouse") return;
		// Flight gives the position on the canvas in its backing pixels, having taken out the page offset, CSS scale,
		// border, padding and object-fit.
		final x = action == 3 ? 0.0 : event.x;
		final y = action == 3 ? 0.0 : event.y;
		final hostX = event.x;
		final hostY = event.y;
		final timeStamp = event.timeStamp;
		if (action != 0)
		{
			currentStage.__dispatchPendingMouseEvent();
			if (stage != currentStage) return;
		}
		currentStage.__setMouseModifiers(event.ctrlKey, event.altKey, event.shiftKey, event.metaKey);
		if (direct)
		{
			final id = Std.int(event.pointerId);
			if (action == 1 && event.isPrimary && __webPrimaryContact == null)
				__webPrimaryContact = id;
			final emulateMouse = __webPrimaryContact == id;
			if (emulateMouse && action >= 2) __webPrimaryContact = null;
			currentStage.__onDirectTouch(id, event.isPrimary, event.width, event.height, event.pressure, x, y, action);
			if (!emulateMouse || stage != currentStage || __closing) return;
		}
		if (action == 3)
		{
			__pointerClicks.clear();
			currentStage.__cancelPointer();
		}
		else if (action == 0)
		{
			currentStage.__queueMouseMove(x, y, direct);
			__publishWindowMouse(x / scale, y / scale);
		}
		else
		{
			final button = direct ? 0 : Std.int(event.button);
			final pressed = action == 1;
			currentStage.__onMouseButton(x, y, button, pressed, __pointerClickCount(button, hostX, hostY, timeStamp, pressed), direct);
			if (stage == currentStage) __publishWindowMouse(x / scale, y / scale, button, pressed);
		}
	}

	private function __onWebWheel(event:InputPointerData):Void
	{
		var currentStage = stage;
		if (currentStage == null) return;
		currentStage.__dispatchPendingMouseEvent();
		if (stage != currentStage) return;
		currentStage.__setMouseModifiers(event.ctrlKey, event.altKey, event.shiftKey, event.metaKey);
		var delta = event.wheelMode == "pixels" ? -event.deltaY * scale : -event.deltaY;
		if (currentStage.__onMouseWheel(delta).isDefaultPrevented()) __webWindow.input.cancelWheelDefault();
	}

	private function __onWebFrame(delta:Float):Void
	{
		__sharedWindow.update.dispatch(delta);
		final currentStage = stage;
		if (currentStage == null) return;
		final allowHighDPI = Reflect.field(__attributes, "allowHighDPI") == true;
		if (__webWindow.syncBrowserZoom(allowHighDPI))
			currentStage.__onBrowserZoom(__webWindow.browserZoomFactor, allowHighDPI);
		__drawStage(__advanceDisplayFrame(Std.int(delta)));
	}

	private function __presentStage(currentStage:Stage):Void
	{
		openfl.display._internal.FlightWebCaptureState.updateStage(currentStage);
		__webWindow.frame.setSmoothing(currentStage.quality != StageQuality.LOW);
		var transform = currentStage.__displayMatrix;
		__webWindow.frame.render(currentStage.__flightNode, currentStage.color, __renderStage3D, cast transform, currentStage);
		FlightSignals.emitSignal(cast onRender, context);
		if (stage == currentStage && __renderContext != null) __sharedWindow.render.dispatch(__renderContext);
	}
	#end

	#if (openfl_flight_web || openfl_flight_native_host)
	/** Draws the current display list without advancing the frame timeline. **/
	private function __drawStage(current:Stage):Void
	{
		if (current == null || stage != current || __drawingStage || __closing) return;
		#if openfl_flight_web
		if (!__webWindow.frame.canRender() || (__webWindow.frame.context != null && __renderContext == null)) return;
		#else
		if (__width <= 0 || __height <= 0 || __renderContext == null) return;
		#end
		__drawingStage = true;
		try
		{
			final preserveForCairo = #if openfl_flight_native_host __renderContext.type == lime.graphics.RenderContextType.CAIRO #else false #end;
			#if ((cpp || neko) && hxtelemetry && !macro && openfl_flight_native_host)
			current.__renderWithTelemetry(dirty -> {
				if (!__closeAfterDesktopDraw) __presentStage(current, dirty);
			}, preserveForCairo);
			#else
			final dirty = current.__renderBeforeDraw(preserveForCairo);
			#if openfl_flight_web
			if (stage == current) __presentStage(current);
			#else
			if (!__closeAfterDesktopDraw) __presentStage(current, dirty);
			#end
			#end
		}
		catch (error:Dynamic)
		{
			__drawingStage = false;
			throw error;
		}
		__drawingStage = false;
		#if openfl_flight_native_host
		if (__closeAfterDesktopDraw) __closeDesktopWindow();
		#end
	}

	private function __advanceDisplayFrame(delta:Int):Stage
	{
		final currentStage = stage;
		if (currentStage == null) return null;
		if (application.window == this) application.onUpdate.dispatch(delta); else __onApplicationUpdate(delta);
		if (stage != currentStage) return null;
		currentStage.__advanceFrame();
		return stage == currentStage ? currentStage : null;
	}

	private function __onApplicationUpdate(delta:Int):Void
	{
		final currentStage = stage;
		if (currentStage == null) return;
		currentStage.__deltaTime = delta;
		currentStage.__dispatchPendingMouseEvent();
	}

	private var __publishingWindowMouse:Bool = false;

	private function __publishWindowMouse(x:Float, y:Float, ?button:Int, pressed:Bool = false):Void
	{
		final publishing = __publishingWindowMouse;
		__publishingWindowMouse = true;
		try
		{
			if (button == null)
			{
				final signal:lime.app.Event<Float->Float->Void> = onMouseMove;
				signal.dispatch(x, y);
			}
			else
			{
				final signal:lime.app.Event<Float->Float->Int->Void> = pressed ? onMouseDown : onMouseUp;
				signal.dispatch(x, y, button);
			}
		}
		catch (error:Dynamic)
		{
			__publishingWindowMouse = publishing;
			throw error;
		}
		__publishingWindowMouse = publishing;
	}

	private function __onExplicitMouseButton(x:Float, y:Float, button:Int, pressed:Bool):Void
	{
		final currentStage = stage;
		if (currentStage == null || __publishingWindowMouse) return;
		currentStage.__dispatchPendingMouseEvent();
		if (stage != currentStage) return;
		final count = __pointerClicks.get(button)?.count ?? 0;
		currentStage.__onMouseButton(x * scale, y * scale, button, pressed, count);
	}
	#end

	#if openfl_flight_native_host
	@:noCompletion public function __openDesktopGl():NativeStage3DGL
	{
		return __desktopHost?.renderContext?.gl;
	}

	private function __openDesktopWindow(attributes:Dynamic):Void
	{
		__width = Reflect.field(attributes, "width") ?? 800;
		__height = Reflect.field(attributes, "height") ?? 600;
		__frameRate = Reflect.field(attributes, "frameRate") ?? 60.0;
		__visible = Reflect.field(attributes, "visible") != false;
		var root:String = Reflect.field(attributes, "storageRoot");
		final name = haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(Sys.programPath()));
		if (FlightDesktopHost.current == null)
		{
			if (root == null) root = haxe.io.Path.join([@:privateAccess openfl.filesystem.File.__nativeSpecialDirectory("appData"), name]);
			root = sys.FileSystem.absolutePath(root);
			if (!sys.FileSystem.exists(root)) sys.FileSystem.createDirectory(root);
		}
		final backend:FlightDesktopBackend = cast (Reflect.field(attributes, "flightBackend") ?? application.window?.__desktopHost?.backend);
		__desktopHost = new FlightDesktopHost(__title, __width, __height, __visible, root, name, backend, Reflect.field(attributes, "context"));
		__renderContext = __desktopHost.renderContext;
		#if openfl_flight_desktop_context_loss
		__desktopContextAttributes = __renderContext.attributes;
		onRenderContextLost = __desktopContextLost = new lime.app.Event<Void->Void>();
		onRenderContextRestored = __desktopContextRestored = new lime.app.Event<lime._internal.flight.HostRenderContext->Void>();
		#end
		if (Reflect.hasField(attributes, "resizable"))
			__desktopHost.windowCommand(FlightDesktopWindowCommand.RESIZABLE, Reflect.field(attributes, "resizable") == true ? 1 : 0);
		if (Reflect.field(attributes, "borderless") == true) __desktopHost.windowCommand(FlightDesktopWindowCommand.DECORATED, 0);
	}

	private function __pumpDesktop():Void
	{
		if (__desktopHost == null) return;
		if (!__desktopHost.pump(__visible)) __closeDesktopWindow();
		#if openfl_flight_desktop_context_loss
		else __pollDesktopRenderContext(true);
		#end
	}

	#if openfl_flight_desktop_context_loss
	private function __pollDesktopRenderContext(allowRestore:Bool = false):Void
	{
		final current = stage;
		final host = __desktopHost;
		if (current == null || host == null || __closing) return;
		if (__renderContext != null)
		{
			if (!host.pollContextLoss()) return;
			for (layer in current.stage3Ds) layer.__lostContext();
			__renderContext = null;
			__desktopStage3DRender = null;
			host.retireRenderContext();
			if (host.backend == FlightDesktopBackend.SDL) __desktopRestoreAfter = haxe.Timer.stamp();
			__desktopContextLost.dispatch();
			if (stage == current && !__closeAfterDesktopDraw) __sharedWindow.renderContextChanged.dispatch(null);
		}
		else if (allowRestore && __desktopRestoreAfter != null)
		{
			final now = haxe.Timer.stamp();
			if (now < __desktopRestoreAfter) return;
			if (!host.restoreGl(__desktopContextAttributes))
			{
				__desktopRestoreAfter = now + 0.25;
				return;
			}
			__desktopRestoreAfter = null;
			__renderContext = host.renderContext;
			for (layer in current.stage3Ds)
			{
				layer.__restoreContext();
				if (stage != current || __closeAfterDesktopDraw) return;
			}
			current.__setRenderDirty();
			__desktopContextRestored.dispatch(__renderContext);
			if (stage == current && !__closeAfterDesktopDraw) __sharedWindow.renderContextChanged.dispatch(__renderContext);
		}
	}
	#end

	private function __advanceDesktopFrame():Float
	{
		if (__desktopHost == null) return Math.POSITIVE_INFINITY;
		final time = haxe.Timer.stamp();
		if (time < __desktopNextFrame) return __desktopNextFrame;
		__desktopPressedSinceFrame.clear();
		final elapsed = (time - (__desktopLastFrame ?? time)) * 1000;
		if (!__onDesktopFrame(elapsed)) __closeDesktopWindow();
		__desktopLastFrame = time;
		__desktopNextFrame = __frameRate > 0 ? time + 1 / __frameRate : time;
		return __desktopHost == null ? Math.POSITIVE_INFINITY : __desktopNextFrame;
	}

	private function __syncDesktopBounds():Void
	{
		final current = stage;
		if (current == null || __desktopHost == null) return;
		final bounds = __desktopHost.getBounds();
		final moved = __x != bounds.x || __y != bounds.y;
		final resized = __width != bounds.width || __height != bounds.height;
		final fullscreen = __desktopHost.isFullscreen();
		final fullscreenChanged = __fullscreen != fullscreen;
		__x = bounds.x;
		__y = bounds.y;
		__desktopRequestedX = null;
		__desktopRequestedY = null;
		__desktopRequestedWidth = null;
		__desktopRequestedHeight = null;
		__width = bounds.width;
		__height = bounds.height;
		__fullscreen = fullscreen;
		if (fullscreenChanged) current.__syncWindowFullscreen();
		else if (resized) current.__resize();
		if (stage == current && resized) __sharedWindow.resized.dispatch(__windowMetrics());
		if (stage == current && current.nativeWindow != null)
		{
			if (moved) current.nativeWindow.window_onMove(__x, __y);
			if (stage == current && resized) current.nativeWindow.window_onResize(__width, __height);
		}
		if (stage == current && moved) __sharedWindow.moved.dispatch({x: bounds.x, y: bounds.y});
		if (stage == current && fullscreenChanged) __sharedWindow.fullscreenChanged.dispatch(fullscreen);
	}

	private function __onDesktopPointer(event:FlightDesktopPointerEvent):Void
	{
		if (event.action == ENTER) return;
		__syncDesktopBounds();
		final current = stage;
		if (current == null) return;
		if (event.action == LEAVE)
		{
			current.__onWindowLeave();
			return;
		}
		if (event.action != MOVE)
		{
			current.__dispatchPendingMouseEvent();
			if (stage != current) return;
		}
		if (event.contact == null && event.action == UP && __desktopPressedSinceFrame.remove(event.button) && !__drawingStage)
		{
			// A slow frame can leave both edges queued in one native turn.
			// Let a due frame observe the press before delivering its release.
			__advanceDesktopFrame();
			if (stage != current) return;
		}
		current.__setMouseModifiers(event.control, event.alt, event.shift, event.command);
		final contact = event.contact;
		if (contact != null)
		{
			final action = switch (event.action)
			{
				case MOVE: 0;
				case DOWN: 1;
				case UP: 2;
				case CANCEL: 3;
				default: return;
			};
			// Lime's desktop touch events round positions in backing pixels before applying the Stage transform.
			current.__onDirectTouch(contact.id, false, contact.width > 0 ? contact.width : 1, contact.height > 0 ? contact.height : 1,
				contact.pressure, Math.round(event.x * scale), Math.round(event.y * scale), action);
			return;
		}
		switch (event.action)
		{
			case MOVE:
				current.__queueMouseMove(event.x * scale, event.y * scale, event.fromTouch);
				__publishWindowMouse(event.x, event.y);
			case DOWN, UP:
				final pressed = event.action == DOWN;
				if (pressed) __desktopPressedSinceFrame.set(event.button, true);
				final count = __pointerClickCount(event.button, event.x, event.y, event.timeStamp, pressed);
				current.__onMouseButton(event.x * scale, event.y * scale, event.button, pressed, count, event.fromTouch);
				if (stage == current) __publishWindowMouse(event.x, event.y, event.button, pressed);
			case WHEEL:
				// SDL already reports positive values for wheel-up, as Lime does.
				final delta = __desktopHost.backend == FlightDesktopBackend.SDL ? event.deltaY : -event.deltaY;
				current.__onMouseWheel(event.wheelPixels ? delta * scale : delta);
			case CANCEL:
				__pointerClicks.clear();
				__desktopPressedSinceFrame.clear();
				current.__cancelPointer();
			case RELATIVE_MOVE, LEAVE, ENTER:
		}
	}

	private function __onDesktopFocus(active:Bool):Void
	{
		// The Stage receives its close-specific deactivation before desktop teardown.
		if (__desktopHost.input.events.closed) return;
		__syncDesktopBounds();
		final current = stage;
		if (current == null) return;
		if (active) current.__windowFocusIn(); else
		{
			__pointerClicks.clear();
			__desktopPressedSinceFrame.clear();
			current.__windowFocusOut();
		}
		if (stage == current && current.nativeWindow != null)
		{
			if (active) current.nativeWindow.window_onFocusIn(); else current.nativeWindow.window_onFocusOut();
		}
	}

	private function __onDesktopFrame(delta:Float):Bool
	{
		__syncDesktopBounds();
		if (stage == null) return false;
		__sharedWindow.update.dispatch(delta);
		#if (openfl_flight_desktop_context_loss && openfl_flight_stage3d_wgpu_preview)
		// An update listener can run before Winit has delivered a GPU-loss callback.
		if (__desktopHost?.backend == FlightDesktopBackend.WINIT) __pollDesktopRenderContext();
		#end
		if (stage == null) return false;
		final current = __advanceDisplayFrame(Std.int(delta));
		#if openfl_flight_desktop_context_loss
		__pollDesktopRenderContext();
		#end
		__drawStage(current);
		return stage != null;
	}

	private function __presentStage(current:Stage, dirty:Bool):Void
	{
		final software = __desktopHost.renderCairoStage(current, Std.int(__width * scale), Std.int(__height * scale), dirty);
		if (software != null)
		{
			if (!software && !__closeAfterDesktopDraw)
			{
				#if openfl_flight_desktop_context_loss
				__pollDesktopRenderContext();
				#end
				if (context != null) throw new haxe.Exception("Flight could not present the Cairo frame.");
			}
			return;
		}
		final gl = __desktopHost.backend == FlightDesktopBackend.SDL;
		final renderEvents = #if openfl_flight_desktop_render_events gl ? __desktopRenderEvents : null #else null #end;
		final m = current.__displayMatrix;
		final transform = flight.Geometry.createMatrix(m.a, m.b, m.c, m.d, m.tx, m.ty);
		var rendered:Bool;
		#if openfl_flight_desktop_graphics_frame
		final graphicsFrame = new openfl.display._internal.FlightDesktopGraphicsFrame();
		#end
		try
		{
			openfl.display._internal.FlightDesktopDisplayNodes.prepareFrame(current, renderEvents
				#if openfl_flight_desktop_graphics_frame , graphicsFrame #end);
			#if openfl_flight_desktop_graphics_frame
			graphicsFrame.begin();
			#end
			rendered = __desktopHost.renderScene(current.__flightNode, gl ? __desktopStage3DRender : null, transform, current.color, current, renderEvents
				#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
				, gl ? null : pass -> __renderWgpuStage3D(current, pass)
				#end
			);
		}
		catch (error:Dynamic)
		{
			flight.Geometry.freeMatrix(transform);
			if (renderEvents != null) renderEvents.clear();
			#if openfl_flight_desktop_graphics_frame
			graphicsFrame.end(false);
			#end
			throw error;
		}
		flight.Geometry.freeMatrix(transform);
		if (renderEvents != null) renderEvents.clear();
		#if openfl_flight_desktop_graphics_frame
		graphicsFrame.end(rendered);
		#end
		if (!rendered && !__closeAfterDesktopDraw)
		{
			#if openfl_flight_desktop_context_loss
			__pollDesktopRenderContext();
			#end
			if (context != null) throw new haxe.Exception("Flight could not present the desktop frame.");
		}
	}

	#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
	private function __renderWgpuStage3D(current:Stage, pass:openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass):Bool
	{
		for (layer in current.stage3Ds)
		{
			final context = layer.context3D;
			if (context?.__wgpu == null) continue;
			final x = Math.ceil(layer.x * scale - 0.5);
			final y = Math.floor(layer.y * scale + 0.5);
			if (!context.__wgpu.composite(pass, x, y, layer.visible)) return false;
		}
		return true;
	}
	#end

	#if openfl_flight_desktop_keyboard
	private function __onDesktopKeyboard(event:FlightDesktopKeyboardEvent):Void
	{
		final current = stage;
		if (current == null) return;
		current.__dispatchPendingMouseEvent();
		if (stage != current) return;
		switch (event)
		{
			case KeyDown(key): __dispatchDesktopKey(current, key, true);
			case KeyUp(key): __dispatchDesktopKey(current, key, false);
			case TextInput(text):
				if (!__suppressDesktopText) __dispatchCommittedWindowText(text);
				__suppressDesktopText = false;
			case TextEdit(text, start, length):
				if (__textInputEnabled) __sharedWindow.textEdit.dispatch({text: text, start: start, length: length});
		}
	}

	private function __dispatchDesktopKey(current:Stage, key:FlightDesktopKey, down:Bool):Void
	{
		final type = down ? KeyboardEvent.KEY_DOWN : KeyboardEvent.KEY_UP;
		final keyCode = openfl.ui._internal.FlightKeyCodes.toOpenFL(key.keyCode);
		final charCode = openfl.ui.Keyboard.__getCharCode(keyCode, key.shift, false);
		final hostCanceled = __publishWindowKey(down, key.keyCode, key.control, key.alt, key.shift, key.command);
		if (stage != current) return;
		final event = current.__dispatchKey(type, charCode, keyCode, key.location, key.control, key.alt, key.shift, key.command);
		__suppressDesktopText = down && (hostCanceled || event.isDefaultPrevented() || current.__cancelKeySignal
			|| (stage == current && current.focus != null && current.focus.__editDesktopText(key)));
	}
	#end

	private function __closeDesktopWindow():Void
	{
		if (__desktopHost == null || __closing) return;
		if (__drawingStage)
		{
			__closeAfterDesktopDraw = true;
			return;
		}
		__closing = true;
		final current = stage;
		var closeError:haxe.Exception = null;
		if (current != null)
		{
			for (layer in current.stage3Ds) if (layer.context3D != null) layer.context3D.dispose(false);
			closeError = __deactivateClosingStage(current);
			if (openfl.Lib.current.parent == current) current.removeChild(openfl.Lib.current);
			current.__closeDesktopScene();
		}
		try __desktopHost.close() catch (error:haxe.Exception)
		{
			if (!__desktopHost.input.events.closed) throw error;
			if (closeError == null) closeError = error;
		}
		__desktopHost = null;
		__desktopStage3DRender = null;
		application.onUpdate.remove(__onApplicationUpdate);
		application.__forgetDesktopWindow(this);
		stage = null;
		__renderContext = null;
		if (current != null && current.nativeWindow != null) current.nativeWindow.window_onClose();
		if (closeError != null) throw closeError;
		application.__checkForAllWindowsClosed();
	}
	#end

	#if (openfl_flight_web || openfl_flight_native_host)
	private function __setSystemCursor(value:MouseCursor):Void
	{
		final cursor:lime._internal.flight.WindowCursor = switch (value)
		{
			case null: Hidden;
			case MouseCursor.BUTTON: Pointer;
			case MouseCursor.HAND: Move;
			case MouseCursor.IBEAM: Text;
			case "crosshair": Crosshair;
			case "wait": Wait;
			case "resize_nesw": ResizeNorthEastSouthWest;
			case "resize_ns": ResizeVertical;
			case "resize_nwse": ResizeNorthWestSouthEast;
			case "resize_we": ResizeHorizontal;
			case "waitarrow": Progress;
			default: Arrow;
		};
		if (__sharedWindow != null) __sharedWindow.setCursor(cursor);
	}

	private function __pointerClickCount(button:Int, x:Float, y:Float, timeStamp:Float, pressed:Bool):Int
	{
		final last = __pointerClicks.get(button);
		if (!pressed) return last == null ? 1 : last.count;
		// Flight supplies normalized milliseconds on all three hosts.
		final consecutive = last != null && timeStamp >= last.timeStamp && timeStamp - last.timeStamp < 500
			&& Math.abs(x - last.x) <= 32 && Math.abs(y - last.y) <= 32;
		final count = consecutive ? Std.int(Math.min(last.count + 1, 255)) : 1;
		__pointerClicks.set(button, {x: x, y: y, timeStamp: timeStamp, count: count});
		return count;
	}

	private function __publishSharedWindow(meta:Map<String, String>):Void __sharedWindow.publish(meta);

	private inline function __windowMetrics():lime._internal.flight.WindowHost.WindowMetrics
		return {width: width, height: height, scale: scale};

	private function __makeSharedWindow(events:lime._internal.flight.WindowEvents):lime._internal.flight.WindowHost
	{
		final keyDown = new lime.app.Event<lime.ui.KeyCode->lime.ui.KeyModifier->Void>();
		final keyUp = new lime.app.Event<lime.ui.KeyCode->lime.ui.KeyModifier->Void>();
		onKeyDown = keyDown;
		onKeyUp = keyUp;
		final host = new lime._internal.flight.WindowHost(events, {
			measure: __windowMetrics,
			context: () -> __renderContext,
			getFrameRate: () -> frameRate,
			setFrameRate: set_frameRate,
			getTitle: () -> title,
			setTitle: set_title,
			getVisible: () -> visible,
			setVisible: set_visible,
			#if openfl_flight_native_host
			position: () -> {
				final bounds = __desktopHost?.getBounds();
				return {x: __desktopRequestedX ?? bounds?.x ?? __x, y: __desktopRequestedY ?? bounds?.y ?? __y};
			},
			move: move,
			focus: focus,
			setSizeLimit: (minimum, width, height) ->
				__desktopHost.windowCommand(minimum ? FlightDesktopWindowCommand.MINIMUM_SIZE : FlightDesktopWindowCommand.MAXIMUM_SIZE, width, height),
			setBorderless: value -> __desktopHost.windowCommand(FlightDesktopWindowCommand.DECORATED, value ? 0 : 1),
			setResizable: value -> __desktopHost.windowCommand(FlightDesktopWindowCommand.RESIZABLE, value ? 1 : 0),
			setCursor: value -> __desktopHost.windowCommand(FlightDesktopWindowCommand.CURSOR, value.desktopStyle()),
			#if openfl_flight_desktop_display_modes
			displays: __desktopHost.displayOperations(),
			#end
			#if openfl_flight_desktop_window_icon
			setIcon: (pixels, width, height) -> __desktopHost.setIcon(pixels, width, height),
			#end
			#if openfl_flight_desktop_window_capture
			capture: __desktopHost.captureOperations(),
			#end
			#if openfl_flight_desktop_window_mouse_lock
			getMouseLock: () -> __desktopHost.getMouseLock(),
			setMouseLock: value -> __desktopHost.setMouseLock(value),
			#end
			#if openfl_flight_desktop_window_controls
			alert: (message, title) -> __desktopHost.alert(message, title),
			getOpacity: () -> __desktopHost.getOpacity(),
			setOpacity: value -> __desktopHost.setOpacity(value),
			warpMouse: (x, y) -> __desktopHost.windowCommand(FlightDesktopWindowCommand.WARP_MOUSE, x, y),
			setTextInputRect: bounds -> __desktopHost.setTextInputRect(bounds),
			#end
			getFullscreen: () -> fullscreen,
			setFullscreen: set_fullscreen,
			getPlacement: () -> minimized ? Minimized : maximized ? Maximized : Normal,
			setPlacement: placement -> {
				switch (placement)
				{
					case Normal:
						if (minimized) minimized = false;
						else if (maximized) maximized = false;
					case Minimized: minimized = true;
					case Maximized: maximized = true;
				}
				return minimized ? Minimized : maximized ? Maximized : Normal;
			},
		#elseif openfl_flight_web
			getFullscreen: () -> __webWindow.isElementFullscreen(__webWindow.canvas.ownerDocument.documentElement),
			setFullscreen: value -> __webWindow.setElementFullscreen(__webWindow.canvas.ownerDocument.documentElement, value),
			setCursor: value -> {
				__webCursor.setCursor(value.webStyle());
				return true;
			},
			alert: (message, _) -> { if (message != null) __webWindow.canvas.ownerDocument.defaultView.alert(message); },
			#end
			resize: resize,
			close: close,
			exec: #if openfl_flight_native_host application.exec #else () -> 0 #end,
			textInputEnabled: () -> textInputEnabled,
			setTextInputEnabled: value -> textInputEnabled = value,
			#if openfl_flight_web
			setTextInputRect: bounds -> __webWindow.input.setTextInputRect(bounds),
			#end
			exitCode: #if openfl_flight_native_host () -> application.__desktopExitCode ?? 0 #else () -> 0 #end
		}, __attributes, stage);
		host.keyboard.subscribe(key -> {
			if (key.down) keyDown.dispatch(key.code, key.modifier) else keyUp.dispatch(key.code, key.modifier);
		});
		#if openfl_flight_native_host
		host.notifications.subscribe(notification -> {
			switch (notification)
			{
				case Minimize:
					__minimized = true;
					__maximized = false;
					__fullscreen = false;
				case Maximize:
					__minimized = false;
					__maximized = true;
					__fullscreen = false;
				case Restore:
					__minimized = false;
					__fullscreen = false;
				default:
			}
		});
		#end
		return host;
	}

	private function __dispatchCommittedWindowText(text:String):Void
	{
		final current = stage;
		if (current == null) return;
		final focus = current.focus;
		final field = Std.downcast(focus, openfl.text.TextField);
		if (__textInputEnabled || (field != null && field.type == openfl.text.TextFieldType.INPUT))
		{
			final target = focus ?? current;
			final event = new openfl.events.TextEvent(openfl.events.TextEvent.TEXT_INPUT, true, true, text);
			current.__dispatchStack(event, current.__getEventStack(target));
			// A text listener can move focus before the editing listener receives the commit.
			if (!event.isDefaultPrevented() && stage == current && current.focus != null)
			{
				#if openfl_flight_web
				current.focus.__insertFlightText(text);
				#elseif openfl_flight_desktop_keyboard
				current.focus.__insertDesktopText(text);
				#end
			}
		}
		__sharedWindow.textInput.dispatch(text);
	}

	private function __publishWindowKey(down:Bool, code:Int, control:Bool, alt:Bool, shift:Bool, command:Bool):Bool
	{
		__sharedWindow.dispatchKey(down, code, control, alt, shift, command);
		return down ? onKeyDown.canceled : onKeyUp.canceled;
	}

	private function __deactivateClosingStage(current:Stage):haxe.Exception
	{
		try
		{
			current.__windowClosed();
			return null;
		}
		catch (error:haxe.Exception)
		{
			return error;
		}
	}
	#end

	#if ((!lime_flight && lime) && !flash && !openfl_flight_native_host)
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
		#if ((cpp || neko) && hxtelemetry && !macro)
		stage.__renderWithTelemetry(_ -> __drawFlightScene(context));
		#else
		stage.__renderBeforeDraw();
		__drawFlightScene(context);
		#end
	}

	private function __drawFlightScene(context:RenderContext):Void
	{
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

	#if (openfl_flight_web || openfl_flight_native_host || ((!lime_flight && lime) && !flash))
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
			// Match pixel centers covered by OpenFL 9.5.2's Stage3D quad, including half-pixel edges.
			var x = Math.ceil(layer.x * scale - 0.5);
			var framebufferHeight = #if openfl_flight_web __webWindow.canvas.height #else Std.int(this.height * scale) #end;
			var y = framebufferHeight - Math.floor(layer.y * scale + 0.5) - height;
			context3D.__stageBuffers.composite(x, y, width, height);
		}
	}
	#end

	#if ((!lime_flight && lime) && !flash && !openfl_flight_native_host)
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

	#if ((!lime_flight && lime) && !openfl_flight_native_host) override #end
	public function focus():Void
	{
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		super.focus();
		#elseif openfl_flight_web
		if (stage != null) __webWindow.canvas.focus();
		#elseif openfl_flight_native_host
		if (__desktopHost != null) __desktopHost.windowCommand(FlightDesktopWindowCommand.FOCUS);
		#elseif !flash
		if (__flightWindow != null) FlightApplication.focusWindow(cast __flightHost, __flightWindow);
		#end
	}

	#if ((!lime_flight && lime) && !openfl_flight_native_host) override #end
	public function move(x:Int, y:Int):Void
	{
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		super.move(x, y);
		#elseif openfl_flight_web
		if (stage != null) FlightApplication.setWindowPosition(FlightHostWeb.webHostWindowGeometry, __flightWindow, x, y);
		#elseif openfl_flight_native_host
		if (__desktopHost != null && __desktopHost.windowCommand(FlightDesktopWindowCommand.MOVE, x, y))
		{
			__desktopRequestedX = x;
			__desktopRequestedY = y;
		}
		#elseif !flash
		if (__flightWindow != null) FlightApplication.setWindowPosition(cast __flightHost, __flightWindow, x, y);
		#end
		#if (!(!lime_flight && lime) && !openfl_flight_native_host)
		__x = x;
		__y = y;
		#end
	}

	#if ((!lime_flight && lime) && !openfl_flight_native_host) override #end
	public function resize(width:Int, height:Int):Void
	{
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		super.resize(width, height);
		#elseif openfl_flight_web
		if (stage != null && (this.width != width || this.height != height))
		{
			__webWindow.resize(width, height);
			FlightSignals.emitSignal(cast onResize, null);
		}
		#elseif openfl_flight_native_host
		if (__desktopHost != null)
		{
			final minimum = __sharedWindow?.minimumSize;
			final maximum = __sharedWindow?.maximumSize;
			width = __limitDesktopDimension(width, minimum?.width, maximum?.width);
			height = __limitDesktopDimension(height, minimum?.height, maximum?.height);
			__desktopHost.resize(width, height);
			__desktopRequestedWidth = width;
			__desktopRequestedHeight = height;
		}
		#elseif !flash
		if (__flightWindow != null) FlightApplication.setWindowSize(cast __flightHost, __flightWindow, width, height);
		#end
		#if (!(!lime_flight && lime) && !openfl_flight_native_host)
		__width = width;
		__height = height;
		#end
	}

	#if ((!lime_flight && lime) && !openfl_flight_native_host) override #end
	public function close():Void
	{
		#if (openfl_flight_web || openfl_flight_native_host)
		if (__closing) return;
		#end
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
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
		#elseif openfl_flight_native_host
		if (stage.nativeWindow == null || stage.nativeWindow.__desktopCanClose()) __closeDesktopWindow();
		return;
		#elseif !flash
		if (__flightWindow != null)
		{
			FlightApplication.closeWindow(cast __flightHost, __flightWindow);
			FlightApplication.disposeApplicationWindow(__flightWindow);
		}
		#end
		#if (!flash && (!lime_flight && lime) && !openfl_flight_native_host)
		application.removeModule(stage);
		#end
		stage = null;
	}

	#if (openfl_flight_web || openfl_flight_desktop_window_controls)
	public function setTextInputRect<T:lime._internal.flight.TextInputRectangle>(value:T):T
	{
		final setRect = __sharedWindow?.operations.setTextInputRect;
		if (setRect != null && !__closing) setRect(value);
		return value;
	}
	#end

	#if openfl_flight_native_host
	private inline function get_frameRate():Float return __frameRate;
	private inline function set_frameRate(value:Float):Float return __frameRate = value;
	private inline function get_fullscreen():Bool return __fullscreen;
	private function set_fullscreen(value:Bool):Bool
	{
		if (__desktopHost != null && (__fullscreen != value || __desktopRequestedFullscreen != value)
			&& __desktopHost.windowCommand(FlightDesktopWindowCommand.FULLSCREEN, value ? 1 : 0))
			__desktopRequestedFullscreen = value;
		return __fullscreen;
	}
	private static function __limitDesktopDimension(value:Int, minimum:Null<Float>, maximum:Null<Float>):Int
	{
		if (minimum != null && value < Std.int(minimum)) return Std.int(minimum);
		if (maximum != null && maximum > 0 && value > Std.int(maximum)) return Std.int(maximum);
		return value;
	}
	private inline function get_width():Int return __desktopRequestedWidth ?? __width;
	private function set_width(value:Int):Int
	{
		resize(value, height);
		return width;
	}
	private inline function get_height():Int return __desktopRequestedHeight ?? __height;
	private function set_height(value:Int):Int
	{
		resize(width, value);
		return height;
	}
	private inline function get_scale():Float return __scale;
	private function set_scale(value:Float):Float
	{
		__scale = value;
		if (stage != null) stage.__resize();
		return value;
	}
	private inline function get_textInputEnabled():Bool return __textInputEnabled;
	private inline function set_textInputEnabled(value:Bool):Bool return __textInputEnabled = value;

	private inline function get_x():Int return __desktopRequestedX ?? __x;
	private function set_x(value:Int):Int
	{
		move(value, __desktopRequestedY ?? __y);
		return value;
	}
	private inline function get_y():Int return __desktopRequestedY ?? __y;
	private function set_y(value:Int):Int
	{
		move(__desktopRequestedX ?? __x, value);
		return value;
	}
	private inline function get_title():String return __title;
	private function set_title(value:String):String
	{
		if (__desktopHost != null && __desktopHost.setTitle(value)) __title = value;
		return __title;
	}
	private inline function get_visible():Bool return __visible;
	private function set_visible(value:Bool):Bool
	{
		if (__desktopHost != null && __desktopHost.windowCommand(FlightDesktopWindowCommand.VISIBLE, value ? 1 : 0)) __visible = value;
		return __visible;
	}
	private inline function get_minimized():Bool return __minimized;
	private function set_minimized(value:Bool):Bool
	{
		if (__minimized != value && __desktopHost != null
			&& __desktopHost.windowCommand(value ? FlightDesktopWindowCommand.MINIMIZE : FlightDesktopWindowCommand.RESTORE))
		{
			__minimized = value;
			if (value) __maximized = false;
			if (stage != null && stage.nativeWindow != null)
			{
				if (value) stage.nativeWindow.window_onMinimize(); else stage.nativeWindow.window_onRestore();
			}
		}
		return __minimized;
	}
	private inline function get_maximized():Bool return __maximized;
	private function set_maximized(value:Bool):Bool
	{
		if (__maximized != value && __desktopHost != null
			&& __desktopHost.windowCommand(value ? FlightDesktopWindowCommand.MAXIMIZE : FlightDesktopWindowCommand.RESTORE))
		{
			__maximized = value;
			if (value) __minimized = false;
			if (stage != null && stage.nativeWindow != null)
			{
				if (value) stage.nativeWindow.window_onMaximize(); else stage.nativeWindow.window_onRestore();
			}
		}
		return __maximized;
	}
	#elseif !(!lime_flight && lime)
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
		if (stage != null && __flightWindow.fullscreen != value)
			FlightHostWeb.webHostWindowFullscreen.setFullscreen(__flightWindow, value);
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
		#if openfl_flight_web
		if (__webWindow != null && !__closing) __textInputEnabled = __webWindow.input.setTextInputEnabled(value);
		#else
		textInputEnabled = value;
		#end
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
		if (stage != null) __webWindow.setTitle(value);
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
		if (stage != null) __webWindow.setVisible(value);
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
