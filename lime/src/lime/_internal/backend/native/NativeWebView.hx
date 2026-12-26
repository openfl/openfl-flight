package lime._internal.backend.native;

#if (lime >= "8.4.0-rc.1")

import lime.ui.FocusDirection;
import haxe.crypto.Base64;
import lime.app.Future;
import lime.app.Promise;
import lime.graphics.Image;
import lime.ui.MouseButton;
import lime.ui.WebView;
import lime.ui.WebViewAttributes;
import lime.ui.WebViewPDFOptions;

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeApplication)
@:access(lime.ui.Window)
class NativeWebView
{
	// See project/include/ui/WebView.h
	private static inline var FLAG_CONTEXT_MENU:Int = 0x01;
	private static inline var FLAG_KEYBOARD_SHORTCUTS:Int = 0x02;
	private static inline var FLAG_DEV_TOOLS:Int = 0x04;
	private static inline var FLAG_STATUS_BAR:Int = 0x08;
	private static inline var FLAG_ZOOM:Int = 0x10;
	private static inline var FLAG_MEDIA_NEEDS_USER_ACTION:Int = 0x20;
	private static inline var FLAG_HIDDEN:Int = 0x40;

	private static inline var FIELD_SEPARATOR:String = "\x1F";
	private static inline var PART_SEPARATOR:String = "\x1D";

	// After what might cancel the close, and just before the application lets the window go
	private static inline var WINDOW_CLOSE_PRIORITY:Int = -9999;

	private static var views = new Map<Int, NativeWebView>();
	#if linux
	private static inline var GTK_POLL_MS = 16.0;
	#end

	public var height(default, null):Int;
	public var visible(default, null):Bool;
	public var width(default, null):Int;
	public var x(default, null):Int;
	public var y(default, null):Int;

	private var handle:#if (!macro && lime_cffi) lime._internal.flight.WebViews #else Dynamic #end;
	private var id:Int;
	private var nextToken:Int;
	private var parent:WebView;
	private var printPaths:Map<Int, String>;
	private var requests:Map<Int, Promise<String>>;

	public function new(parent:WebView, attributes:WebViewAttributes)
	{
		this.parent = parent;

		if (attributes == null) attributes = {};
		var window = parent.window;
		x = attributes.x != null ? attributes.x : 0;
		y = attributes.y != null ? attributes.y : 0;
		width = attributes.width != null ? attributes.width : (window != null ? window.width : 0);
		height = attributes.height != null ? attributes.height : (window != null ? window.height : 0);
		visible = attributes.hidden != true;
		id = -1;
		nextToken = 1;
		printPaths = new Map();
		requests = new Map();

		#if (!macro && lime_cffi)
		var flags = 0;
		if (attributes.contextMenu != false) flags |= FLAG_CONTEXT_MENU;
		if (attributes.keyboardShortcuts != false) flags |= FLAG_KEYBOARD_SHORTCUTS;
		if (attributes.devTools == true #if debug || attributes.devTools == null #end) flags |= FLAG_DEV_TOOLS;
		if (attributes.statusBar != false) flags |= FLAG_STATUS_BAR;
		if (attributes.zoom != false) flags |= FLAG_ZOOM;
		if (attributes.autoplay != true) flags |= FLAG_MEDIA_NEEDS_USER_ACTION;
		if (!visible) flags |= FLAG_HIDDEN;

		if (isSupported())
		{
			if (Lambda.count(views) == 0) register();

			// The window's X11 window, which the view is a child of, as Lime's SDL window gives it: a window without
			// one has no view, as on Lime
			var windowHandle:Null<Float> = window != null ? x11Window(window) : 0;
			var scale = hostScale();

			if (windowHandle != null)
			{
				handle = lime._internal.flight.WebViews.create(windowHandle, Std.int(x * scale), Std.int(y * scale), Std.int(width * scale),
					Std.int(height * scale), flags, attributes.userAgent);
			}

			if (handle != null)
			{
				id = handle.getID();
				views.set(id, this);

				if (window != null)
				{
					window.onClose.add(close, false, WINDOW_CLOSE_PRIORITY);
					window.onMouseDown.add(onWindowMouseDown);
					#if windows
					window.onDisplayScaleChange.add(onWindowScaleChange);
					#end
				}
			}
		}

		if (handle == null)
		{
			// Listeners have no chance to be there yet
			haxe.Timer.delay(function() parent.onError.dispatch("The view could not be created"), 0);
		}
		#end
	}

	public function addInitScript(script:String):Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.addInitScript(script);
		#end
	}

	public function capture():Future<Image>
	{
		#if (!macro && lime_cffi)
		if (handle != null)
		{
			var base64:String = handle.capture();
			if (base64 != null) return Future.withValue(Image.fromBytes(Base64.decode(base64)));
		}
		#end

		return cast Future.withError("The view could not be captured");
	}

	public function close():Void
	{
		if (handle != null)
		{
			var window = parent.window;

			if (window != null)
			{
				window.onClose.remove(close);
				window.onMouseDown.remove(onWindowMouseDown);
				#if windows
				window.onDisplayScaleChange.remove(onWindowScaleChange);
				#end
			}

			#if (!macro && lime_cffi)
			handle.close();
			#end

			views.remove(id);
			handle = null;

			for (token in requests.keys())
			{
				requests.get(token).error("The view has closed");
			}

			requests = new Map();

			parent.onClose.dispatch();
		}
	}

	public function evaluateJavaScript(script:String):Future<String>
	{
		#if (!macro && lime_cffi)
		if (handle != null)
		{
			var promise = new Promise<String>();
			var token = nextToken++;
			requests.set(token, promise);

			handle.evaluateJavaScript(script, token);
			return promise.future;
		}
		#end

		return cast Future.withError("The view is not available");
	}

	public function focus(direction:FocusDirection):Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.focus(direction);
		#end
	}

	public function getCanGoBack():Bool
	{
		#if (!macro && lime_cffi)
		if (handle != null) return handle.getCanGoBack();
		#end

		return false;
	}

	public function getCanGoForward():Bool
	{
		#if (!macro && lime_cffi)
		if (handle != null) return handle.getCanGoForward();
		#end

		return false;
	}

	public function getTitle():String
	{
		#if (!macro && lime_cffi)
		if (handle != null) return handle.getTitle();
		#end

		return null;
	}

	public function getURL():String
	{
		#if (!macro && lime_cffi)
		if (handle != null) return handle.getURL();
		#end

		return null;
	}

	public function goBack():Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.goBack();
		#end
	}

	public function goForward():Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.goForward();
		#end
	}

	public static function isSupported():Bool
	{
		#if (!macro && lime_cffi && lime_webview)
		return lime._internal.flight.WebViews.isSupported();
		#else
		return false;
		#end
	}

	public function load(url:String):Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.load(url);
		#end
	}

	public function loadHTML(html:String):Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.loadHTML(html);
		#end
	}

	public function postMessage(message:String):Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.postMessage(message);
		#end
	}

	public function printToPDF(path:String, options:WebViewPDFOptions):Future<String>
	{
		var promise = new Promise<String>();

		#if (!macro && lime_cffi)
		if (handle != null)
		{
			// A missing folder fails the same way everywhere, and macOS's engine would never answer
			var target = sys.FileSystem.absolutePath(path);
			var directory = haxe.io.Path.directory(target);

			if (directory != "" && !sys.FileSystem.exists(directory))
			{
				promise.error("The folder does not exist: " + directory);
				return promise.future;
			}

			if (options == null) options = {};

			var token = nextToken++;
			requests.set(token, promise);
			printPaths.set(token, path);

			// pageWidth, pageHeight, marginTop, marginRight, marginBottom, marginLeft, scale, landscape, printBackground
			// and repeatTableHeaders, as Lime's binding reads them
			handle.printToPDF(target, [
				options.pageWidth != null ? options.pageWidth : 8.5,
				options.pageHeight != null ? options.pageHeight : 11,
				options.marginTop != null ? options.marginTop : 0.4,
				options.marginRight != null ? options.marginRight : 0.4,
				options.marginBottom != null ? options.marginBottom : 0.4,
				options.marginLeft != null ? options.marginLeft : 0.4,
				options.scale != null ? options.scale : 1.0,
				options.landscape == true ? 1 : 0,
				options.printBackground != false ? 1 : 0,
				options.repeatTableHeaders != false ? 1 : 0
			], token);

			return promise.future;
		}
		#end

		promise.error("The view is not available");
		return promise.future;
	}

	public function reload():Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.reload();
		#end
	}

	public function setBounds(x:Int, y:Int, width:Int, height:Int):Void
	{
		this.x = x;
		this.y = y;
		this.width = width;
		this.height = height;

		#if (!macro && lime_cffi)
		if (handle != null)
		{
			var scale = hostScale();
			handle.setBounds(Std.int(x * scale), Std.int(y * scale), Std.int(width * scale), Std.int(height * scale));
		}
		#end
	}

	public function setVisible(value:Bool):Void
	{
		visible = value;

		#if (!macro && lime_cffi)
		if (handle != null) handle.setVisible(value);
		#end
	}

	public function stop():Void
	{
		#if (!macro && lime_cffi)
		if (handle != null) handle.stop();
		#end
	}

	private function dispatch(type:String, payload:String):Void
	{
		switch (type)
		{
			case "complete":
				parent.onLoad.dispatch();

			case "error":
				parent.onError.dispatch(payload);

			case "focusIn":
				parent.onFocusIn.dispatch();

			case "focusOut":
				parent.onFocusOut.dispatch();

			case "location":
				parent.onURLChange.dispatch(payload);

			case "message":
				parent.onMessage.dispatch(payload);

			case "pdf", "script":
				var parts = payload.split(PART_SEPARATOR);
				var token = Std.parseInt(parts[0]);
				var promise = requests.get(token);
				var path = printPaths.get(token);
				var message = parts.slice(2).join(PART_SEPARATOR);
				requests.remove(token);
				printPaths.remove(token);

				if (promise != null)
				{
					if (parts[1] == "1")
					{
						promise.complete(type == "pdf" ? path : message);
					}
					else
					{
						promise.error(message);
					}
				}

			default:
		}
	}

	// The window's X11 window, as Lime's SDL window gives its native handle, or null where it has none (lime-flight)
	private static function x11Window(window:lime.ui.Window):Null<Float>
	{
		#if (!macro && lime_cffi)
		var host = window.host;
		if (host == null || host.events.closed || host.operations.nativeHandle == null) return null;
		var native = host.operations.nativeHandle();
		// 3 is an X11 window, as the host gives its kinds
		if (native == null || native.kind != 3 || native.handle == 0) return null;
		return native.handle;
		#else
		return null;
		#end
	}

	// Host windows are in pixels on Windows, where a window's own coordinates are not
	private function hostScale():Float
	{
		#if windows
		var window = parent.window;
		return window != null && window.scale > 0 ? window.scale : 1;
		#else
		return 1;
		#end
	}

	private function onWindowMouseDown(_:Float, _:Float, _:MouseButton):Void
	{
		// A click on the window's own content takes the focus back from the view
		#if (!macro && lime_cffi)
		if (handle != null) handle.releaseFocus();
		#end
	}

	#if windows
	private function onWindowScaleChange():Void
	{
		setBounds(x, y, width, height);
	}
	#end

	private static function register():Void
	{
		#if (!macro && lime_cffi)
		NativeApplication.__updateWebViews = update;
		#if linux
		// GTK, which runs the web views here, is given time only when the application's loop runs, and with an idle
		// frame rate that could be a second away, so a page's message, its drawing and its input waited for whatever
		// woke the loop next. While there are any, the loop comes back for it as often as frames would come
		NativeApplication.__webViewsPollDelay = function() return views.iterator().hasNext() ? GTK_POLL_MS : Math.POSITIVE_INFINITY;
		#end

		lime._internal.flight.WebViews.setNavigationHandler(onNavigate);
		#end
	}

	private static function onNavigate():Void
	{
		#if (!macro && lime_cffi)
		var navigation:String = lime._internal.flight.WebViews.getNavigation();
		var separator = navigation.indexOf(FIELD_SEPARATOR);
		var view = views.get(Std.parseInt(navigation.substring(0, separator)));

		if (view != null)
		{
			var event = view.parent.onNavigate;

			// Called from the web engine's own handler, which what a listener throws unwound through: it is
			// thrown again from the frame loop, as for menus and drags, and the navigation goes ahead (#2612)
			try
			{
				event.dispatch(navigation.substring(separator + 1));
			}
			catch (exception:Dynamic)
			{
				NativeApplication.deferException(exception);
				return;
			}

			if (event.canceled) lime._internal.flight.WebViews.cancelNavigation();
		}
		#end
	}

	private static function update():Void
	{
		#if (!macro && lime_cffi)
		#if linux
		// GTK's work has no part in the application's own event loop
		lime._internal.flight.WebViews.processEvents();
		#end

		var record:String;

		while ((record = lime._internal.flight.WebViews.pollEvent()) != null)
		{
			var first = record.indexOf(FIELD_SEPARATOR);
			var second = first >= 0 ? record.indexOf(FIELD_SEPARATOR, first + 1) : -1;
			if (second < 0) continue;

			var view = views.get(Std.parseInt(record.substring(0, first)));
			if (view != null) view.dispatch(record.substring(first + 1, second), record.substring(second + 1));
		}
		#end
	}
}
#end
