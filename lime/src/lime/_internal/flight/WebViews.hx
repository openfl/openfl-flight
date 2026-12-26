package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
private typedef ViewHandle = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef ViewHandle = cpp.Star<cpp.Void>;
#end

/**
	A web view, as Lime 8.4's native library makes one: its WebView glue over StageWebView's client, which loads
	StageWebView's engine, stagewebview-gtk.so, from beside the application as the first view is asked for (native/
	webview, over native/thirdparty/lime/ui and native/thirdparty/stagewebview). It is released when it is collected,
	as Lime's CFFI pointer is. Everything is called on the main thread.
**/
@:noCompletion
@:build(lime._internal.flight.WebViewEngine.place())
class WebViews
{
	private var handle:ViewHandle;

	// The handle is set after, as hxcpp's reflective constructor can't take a pointer
	private function new()
	{
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	public static function isSupported():Bool
	{
		return WebViewAbi.isSupported();
	}

	/**
		A view in a child of `parent`, the window's X11 window, or with a `parent` of 0, one never shown; null when it
		cannot be made
	**/
	public static function create(parent:Float, x:Int, y:Int, width:Int, height:Int, flags:Int, userAgent:String):WebViews
	{
		final agent = text(userAgent);
		final handle = WebViewAbi.create(parent, x, y, width, height, flags, agent == null ? null : pointer(agent));
		if (handle == null) return null;
		final view = new WebViews();
		view.handle = handle;
		return view;
	}

	private static var navigationHandler:Void->Void;

	/** The function a page's navigation is answered by, on the main thread, which may cancel it **/
	public static function setNavigationHandler(handler:Void->Void):Void
	{
		navigationHandler = handler;
		#if hl
		WebViewAbi.setNavigationHandler(handler == null ? null : callNavigationHandler);
		#else
		WebViewAbi.setNavigationHandler(handler == null ? null : cpp.Callable.fromStaticFunction(callNavigationHandler));
		#end
	}

	private static function callNavigationHandler():Void
	{
		if (navigationHandler != null) navigationHandler();
	}

	public static function cancelNavigation():Void
	{
		WebViewAbi.cancelNavigation();
	}

	public static function getNavigation():String
	{
		return takeText(WebViewAbi.getNavigation());
	}

	/** The next record of what happened, as Lime's NativeWebView reads it, or null **/
	public static function pollEvent():String
	{
		return takeText(WebViewAbi.pollEvent());
	}

	public static function processEvents():Void
	{
		WebViewAbi.processEvents();
	}

	public function addInitScript(script:String):Void
	{
		final bytes = text(script ?? "");
		if (bytes != null) WebViewAbi.addInitScript(handle, pointer(bytes));
	}

	public function capture():String
	{
		return takeText(WebViewAbi.capture(handle));
	}

	public function close():Void
	{
		WebViewAbi.close(handle);
	}

	public function evaluateJavaScript(script:String, token:Int):Void
	{
		final bytes = text(script ?? "");
		if (bytes != null) WebViewAbi.evaluateJavaScript(handle, pointer(bytes), token);
	}

	public function focus(direction:Int):Void
	{
		WebViewAbi.focus(handle, direction);
	}

	public function getCanGoBack():Bool
	{
		return WebViewAbi.getCanGoBack(handle);
	}

	public function getCanGoForward():Bool
	{
		return WebViewAbi.getCanGoForward(handle);
	}

	public function getID():Int
	{
		return WebViewAbi.getID(handle);
	}

	public function getTitle():String
	{
		return takeText(WebViewAbi.getTitle(handle));
	}

	public function getURL():String
	{
		return takeText(WebViewAbi.getURL(handle));
	}

	public function goBack():Void
	{
		WebViewAbi.goBack(handle);
	}

	public function goForward():Void
	{
		WebViewAbi.goForward(handle);
	}

	public function load(url:String):Void
	{
		final bytes = text(url ?? "");
		if (bytes != null) WebViewAbi.load(handle, pointer(bytes));
	}

	public function loadHTML(html:String):Void
	{
		final bytes = text(html ?? "");
		if (bytes != null) WebViewAbi.loadHTML(handle, pointer(bytes));
	}

	public function postMessage(message:String):Void
	{
		final bytes = text(message ?? "");
		if (bytes != null) WebViewAbi.postMessage(handle, pointer(bytes));
	}

	/**
		`options`: pageWidth, pageHeight, marginTop, marginRight, marginBottom, marginLeft, scale, landscape,
		printBackground and repeatTableHeaders
	**/
	public function printToPDF(path:String, options:Array<Float>, token:Int):Void
	{
		final bytes = text(path ?? "");
		if (bytes == null) return;
		final values = Bytes.alloc(10 * 8);
		for (i in 0...10) values.setDouble(i * 8, i < options.length ? options[i] : 0);
		WebViewAbi.printToPDF(handle, pointer(bytes), pointer(values), token);
	}

	public function releaseFocus():Void
	{
		WebViewAbi.releaseFocus(handle);
	}

	public function reload():Void
	{
		WebViewAbi.reload(handle);
	}

	public function setBounds(x:Int, y:Int, width:Int, height:Int):Void
	{
		WebViewAbi.setBounds(handle, x, y, width, height);
	}

	public function setVisible(value:Bool):Void
	{
		WebViewAbi.setVisible(handle, value);
	}

	public function stop():Void
	{
		WebViewAbi.stop(handle);
	}

	// Text the native side kept, by its length, or null where it gave none
	private static function takeText(length:Int):String
	{
		if (length < 0) return null;
		final bytes = Bytes.alloc(length);
		final count = WebViewAbi.takeText(length == 0 ? null : pointer(bytes), length);
		return bytes.getString(0, count);
	}

	// UTF-8 with its terminator, or null for text a C string can't hold
	private static function text(value:String):Bytes
	{
		if (value == null || value.indexOf("\x00") >= 0) return null;
		return Bytes.ofString(value + "\x00");
	}

	private static inline function pointer(bytes:Bytes, offset:Int = 0):BytePointer
	{
		#if hl
		return @:privateAccess bytes.b.offset(offset);
		#else
		return cpp.Pointer.arrayElem(bytes.getData(), offset).ptr;
		#end
	}

	#if cpp
	private static function finalize(view:WebViews):Void
	{
		WebViewAbi.release(view.handle);
		view.handle = null;
	}
	#end
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/webview", "flighthost_webview", null, null, ["webview"]))
#if cpp
@:include("flighthost_webview.h")
#end
private extern class WebViewAbi
{
	#if hl @:hlNative("flighthost_webview", "is_supported") #else @:native("flighthost_webview_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_webview", "create") #else @:native("flighthost_webview_create") #end
	static function create(parent:Float, x:Int, y:Int, width:Int, height:Int, flags:Int, userAgent:BytePointer):ViewHandle;

	#if cpp
	@:native("flighthost_webview_release")
	static function release(handle:ViewHandle):Void;
	#end

	#if hl @:hlNative("flighthost_webview", "take_text") #else @:native("flighthost_webview_take_text") #end
	static function takeText(data:BytePointer, length:Int):Int;

	#if hl
	@:hlNative("flighthost_webview", "set_navigation_handler")
	static function setNavigationHandler(handler:Void->Void):Void;
	#else
	@:native("flighthost_webview_set_navigation_handler")
	static function setNavigationHandler(handler:cpp.Callable<Void->Void>):Void;
	#end

	#if hl @:hlNative("flighthost_webview", "cancel_navigation") #else @:native("flighthost_webview_cancel_navigation") #end
	static function cancelNavigation():Void;

	#if hl @:hlNative("flighthost_webview", "get_navigation") #else @:native("flighthost_webview_get_navigation") #end
	static function getNavigation():Int;

	#if hl @:hlNative("flighthost_webview", "poll_event") #else @:native("flighthost_webview_poll_event") #end
	static function pollEvent():Int;

	#if hl @:hlNative("flighthost_webview", "process_events") #else @:native("flighthost_webview_process_events") #end
	static function processEvents():Void;

	#if hl @:hlNative("flighthost_webview", "add_init_script") #else @:native("flighthost_webview_add_init_script") #end
	static function addInitScript(handle:ViewHandle, script:BytePointer):Void;

	#if hl @:hlNative("flighthost_webview", "capture") #else @:native("flighthost_webview_capture") #end
	static function capture(handle:ViewHandle):Int;

	#if hl @:hlNative("flighthost_webview", "close") #else @:native("flighthost_webview_close") #end
	static function close(handle:ViewHandle):Void;

	#if hl @:hlNative("flighthost_webview", "evaluate_java_script") #else @:native("flighthost_webview_evaluate_java_script") #end
	static function evaluateJavaScript(handle:ViewHandle, script:BytePointer, token:Int):Void;

	#if hl @:hlNative("flighthost_webview", "focus") #else @:native("flighthost_webview_focus") #end
	static function focus(handle:ViewHandle, direction:Int):Void;

	#if hl @:hlNative("flighthost_webview", "get_can_go_back") #else @:native("flighthost_webview_get_can_go_back") #end
	static function getCanGoBack(handle:ViewHandle):Bool;

	#if hl @:hlNative("flighthost_webview", "get_can_go_forward") #else @:native("flighthost_webview_get_can_go_forward") #end
	static function getCanGoForward(handle:ViewHandle):Bool;

	#if hl @:hlNative("flighthost_webview", "get_id") #else @:native("flighthost_webview_get_id") #end
	static function getID(handle:ViewHandle):Int;

	#if hl @:hlNative("flighthost_webview", "get_title") #else @:native("flighthost_webview_get_title") #end
	static function getTitle(handle:ViewHandle):Int;

	#if hl @:hlNative("flighthost_webview", "get_url") #else @:native("flighthost_webview_get_url") #end
	static function getURL(handle:ViewHandle):Int;

	#if hl @:hlNative("flighthost_webview", "go_back") #else @:native("flighthost_webview_go_back") #end
	static function goBack(handle:ViewHandle):Void;

	#if hl @:hlNative("flighthost_webview", "go_forward") #else @:native("flighthost_webview_go_forward") #end
	static function goForward(handle:ViewHandle):Void;

	#if hl @:hlNative("flighthost_webview", "load") #else @:native("flighthost_webview_load") #end
	static function load(handle:ViewHandle, url:BytePointer):Void;

	#if hl @:hlNative("flighthost_webview", "load_html") #else @:native("flighthost_webview_load_html") #end
	static function loadHTML(handle:ViewHandle, html:BytePointer):Void;

	#if hl @:hlNative("flighthost_webview", "post_message") #else @:native("flighthost_webview_post_message") #end
	static function postMessage(handle:ViewHandle, message:BytePointer):Void;

	#if hl @:hlNative("flighthost_webview", "print_to_pdf") #else @:native("flighthost_webview_print_to_pdf") #end
	static function printToPDF(handle:ViewHandle, path:BytePointer, options:BytePointer, token:Int):Void;

	#if hl @:hlNative("flighthost_webview", "release_focus") #else @:native("flighthost_webview_release_focus") #end
	static function releaseFocus(handle:ViewHandle):Void;

	#if hl @:hlNative("flighthost_webview", "reload") #else @:native("flighthost_webview_reload") #end
	static function reload(handle:ViewHandle):Void;

	#if hl @:hlNative("flighthost_webview", "set_bounds") #else @:native("flighthost_webview_set_bounds") #end
	static function setBounds(handle:ViewHandle, x:Int, y:Int, width:Int, height:Int):Void;

	#if hl @:hlNative("flighthost_webview", "set_visible") #else @:native("flighthost_webview_set_visible") #end
	static function setVisible(handle:ViewHandle, value:Bool):Void;

	#if hl @:hlNative("flighthost_webview", "stop") #else @:native("flighthost_webview_stop") #end
	static function stop(handle:ViewHandle):Void;
}
#end
