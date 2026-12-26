package lime._internal.flight;

#if openfl_flight_desktop_window
import haxe.io.Bytes;
#end

typedef FlightDesktopWindowBounds =
{
	final x:Int;
	final y:Int;
	final width:Int;
	final height:Int;
}

typedef FlightDesktopScreen =
{
	final bounds:FlightDesktopWindowBounds;
	final modeWidth:Int;
	final modeHeight:Int;
	final refreshRate:Int;
	final primary:Bool;
}

#if openfl_flight_desktop_window
enum abstract FlightDesktopWindowCommand(Int) to Int
{
	var MOVE = 0;
	var FOCUS = 1;
	var FULLSCREEN = 2;
	var VISIBLE = 3;
	var MINIMIZE = 4;
	var MAXIMIZE = 5;
	var RESTORE = 6;
	var MINIMUM_SIZE = 7;
	var MAXIMUM_SIZE = 8;
	var RESIZABLE = 9;
	var CURSOR = 10;
	var WATCH_CLOSE_REQUESTS = 11;
	var TAKE_CLOSE_REQUEST = 12;
	var DECORATED = 13;
	var WARP_MOUSE = 14;
}

#if hl
private typedef GeometryHandle = hl.Bytes;
private typedef WindowHandle = hl.Bytes;
private typedef RecordPointer = hl.Bytes;
#else
@:include("openfl_desktop_window.h")
@:native("DesktopWindowGeometry")
@:unreflective
private extern class NativeGeometry {}

private typedef GeometryHandle = cpp.Star<NativeGeometry>;
private typedef WindowHandle = cpp.ConstStar<cpp.Void>;
private typedef RecordPointer = cpp.Star<cpp.UInt8>;
#end

/** Accesses the host's logical window geometry outside its native event pump. */
@:allow(lime._internal.flight.DesktopWindow)
@:noCompletion
class FlightDesktopWindowGeometry
{
	private final record = Bytes.alloc(16);
	private var geometry:GeometryHandle;
	private var sdlHost:flight.SdlGlHost;
	private var winitHost:flight.WinitHost;
	// Flight's window record; the appearance capability stores the requested opacity here.
	private var appWindow:flight.AppWindow;

	private function new() {}

	private static function requestSdlStencil(options:flight.SdlHostOptions):Void
	{
		DesktopWindowAbi.requestSdlStencil(options);
	}

	private static function requestSdlTransparent(options:flight.SdlHostOptions):Void
	{
		DesktopWindowAbi.requestSdlTransparent(options);
	}

	#if openfl_flight_desktop_window_without_renderer
	/** An SDL window with no GL context or WGPU surface, which the caller draws to through its own graphics API **/
	private static function requestSdlWithoutRenderer(options:flight.SdlHostOptions):Void
	{
		DesktopWindowAbi.requestSdlWithoutRenderer(options);
	}
	#end

	public static function openURL(value:String):Bool
	{
		if (value == null || value == "") return false;
		final url = Bytes.ofString(value);
		final data:RecordPointer = #if hl url.getData() #else cpp.Pointer.arrayElem(url.getData(), 0).ptr #end;
		return DesktopWindowAbi.openURL(data, url.length);
	}

	private static function attach(sdl:flight.SdlGlHost, winit:flight.WinitHost):FlightDesktopWindowGeometry
	{
		var binding = new FlightDesktopWindowGeometry();
		var window:WindowHandle = winit == null ? cast sdl : cast winit;
		binding.geometry = DesktopWindowAbi.attach(window, winit != null);
		if (binding.geometry == null) throw new haxe.Exception("Flight could not provide desktop window geometry.");
		binding.sdlHost = sdl;
		binding.winitHost = winit;
		binding.appWindow = cast flight.App.createAppWindow();
		return binding;
	}

	private function getBounds():FlightDesktopWindowBounds
	{
		var destination:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
		if (!DesktopWindowAbi.read(geometry, destination)) throw new haxe.Exception("Flight could not read the desktop window bounds.");
		return {x: record.getInt32(0), y: record.getInt32(4), width: record.getInt32(8), height: record.getInt32(12)};
	}

	#if openfl_flight_desktop_screens
	private function getScreens():Array<FlightDesktopScreen>
	{
		final recordSize = 32;
		var capacity = 8;
		while (true)
		{
			final records = Bytes.alloc(capacity * recordSize);
			final pointer:RecordPointer = #if hl records.getData() #else cpp.Pointer.arrayElem(records.getData(), 0).ptr #end;
			final count = DesktopWindowAbi.screens(geometry, pointer, capacity);
			if (count <= capacity)
			{
				return [for (i in 0...count) {
					final offset = i * recordSize;
					{
						bounds: {
							x: records.getInt32(offset), y: records.getInt32(offset + 4),
							width: records.getInt32(offset + 8), height: records.getInt32(offset + 12)
						},
						modeWidth: records.getInt32(offset + 16), modeHeight: records.getInt32(offset + 20),
						refreshRate: records.getInt32(offset + 24), primary: records.getInt32(offset + 28) != 0
					};
				}];
			}
			capacity = count;
		}
	}
	#end

	private function resize(width:Int, height:Int):Void
	{
		if (!DesktopWindowAbi.resize(geometry, width, height)) throw new haxe.Exception("Flight could not resize the desktop window.");
	}

	private inline function isActive():Bool return DesktopWindowAbi.active(geometry);
	private inline function isFullscreen():Bool return DesktopWindowAbi.fullscreen(geometry);

	#if openfl_flight_desktop_context_loss
	private inline function watchWgpuLoss(state:flight.WgpuRenderState):Void DesktopWindowAbi.watchWgpuLoss(geometry, state);
	private inline function pollContextLoss():Bool return DesktopWindowAbi.pollContextLoss(geometry);
	private inline function restoreGl():Bool return DesktopWindowAbi.restoreGl(geometry);
	#if openfl_flight_test_context_loss
	private inline function forceContextLoss():Bool return DesktopWindowAbi.forceContextLoss(geometry);
	#end
	#end

	#if openfl_flight_desktop_display_modes
	public static inline function systemDisplayCount():Int return DisplayAbi.count(null);

	public static inline function systemDisplay(index:Int):DisplayInfo return readDisplay(null, index);

	private static function readDisplay(handle:GeometryHandle, index:Int):DisplayInfo
	{
		var buffer = Bytes.alloc(1024);
		while (true)
		{
			final data:RecordPointer = #if hl buffer.getData() #else cpp.Pointer.arrayElem(buffer.getData(), 0).ptr #end;
			final length = DisplayAbi.read(handle, index, data, buffer.length);
			if (length <= 0) return null;
			if (length <= buffer.length) return haxe.Json.parse(buffer.getString(0, length));
			buffer = Bytes.alloc(length);
		}
	}

	private function displayOperations():DisplayInfo.DisplayOperations
	{
		return {
			count: () -> geometry == null ? 0 : DisplayAbi.count(geometry),
			get: index -> geometry == null ? null : readDisplay(geometry, index),
			getMode: () -> getDisplayMode(),
			setMode: mode -> geometry != null && DisplayAbi.setMode(geometry, mode.width, mode.height, mode.refreshRate, mode.pixelFormat)
		};
	}

	private function getDisplayMode():DisplayInfo.DisplayModeInfo
	{
		if (geometry == null) return null;
		final data:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
		if (!DisplayAbi.mode(geometry, data)) return null;
		return {width: record.getInt32(0), height: record.getInt32(4), refreshRate: record.getInt32(8), pixelFormat: record.getInt32(12)};
	}
	#end

	#if openfl_flight_desktop_window_notifications
	private function drainNotifications(listener:WindowHost.WindowNotification->Void):Void
	{
		while (geometry != null)
		{
			final notification = DesktopWindowAbi.takeNotification(geometry);
			if (notification == 0) return;
			listener(notification);
		}
	}
	#end

	#if openfl_flight_desktop_window_drops
	private var dropBuffer = Bytes.alloc(256);

	/** Gives each pending part of a drop: its type (0 a file, 1 text, 2 the start, 3 the end) and its path or text **/
	private function drainDrops(listener:(Int, String)->Void):Void
	{
		while (geometry != null)
		{
			final data:RecordPointer = #if hl dropBuffer.getData() #else cpp.Pointer.arrayElem(dropBuffer.getData(), 0).ptr #end;
			final length = DesktopWindowAbi.takeDrop(geometry, data, dropBuffer.length);
			if (length == 0) return;
			if (length > dropBuffer.length) dropBuffer = Bytes.alloc(length);
			else listener(dropBuffer.get(0), dropBuffer.getString(1, length - 1));
		}
	}
	#elseif openfl_flight_desktop_window_drop_files
	private var dropBuffer = Bytes.alloc(256);

	private function drainFileDrops(listener:String->Void):Void
	{
		while (geometry != null)
		{
			final data:RecordPointer = #if hl dropBuffer.getData() #else cpp.Pointer.arrayElem(dropBuffer.getData(), 0).ptr #end;
			final length = DesktopWindowAbi.takeDropFile(geometry, data, dropBuffer.length);
			if (length == 0) return;
			if (length > dropBuffer.length) dropBuffer = Bytes.alloc(length);
			else listener(dropBuffer.getString(0, length));
		}
	}
	#end

	private function title(value:String):Bool
	{
		final text = Bytes.ofString(value == null ? "" : value);
		final data:RecordPointer = text.length == 0 ? null : #if hl text.getData() #else cpp.Pointer.arrayElem(text.getData(), 0).ptr #end;
		return DesktopWindowAbi.title(geometry, data, text.length);
	}

	#if openfl_flight_desktop_window_icon
	private function setIcon(pixels:Bytes, width:Int, height:Int):Void
	{
		if (pixels == null || pixels.length == 0) return;
		final data:RecordPointer = #if hl pixels.getData() #else cpp.Pointer.arrayElem(pixels.getData(), 0).ptr #end;
		DesktopWindowAbi.setIcon(geometry, data, pixels.length, width, height);
	}
	#end

	#if openfl_flight_desktop_window_native_handles
	/**
		The window's platform handles, for a Vulkan surface: 32 bytes as openfl_desktop_window_native_handles writes
		them (kind 1 Xlib, 2 XCB, 3 Wayland at 0, the display at 8 and the window at 16), or null where there are none.
	**/
	private function nativeHandles():Bytes
	{
		final handles = Bytes.alloc(32);
		final data:RecordPointer = #if hl handles.getData() #else cpp.Pointer.arrayElem(handles.getData(), 0).ptr #end;
		return DesktopWindowAbi.nativeHandles(geometry, data) ? handles : null;
	}
	#end

	#if openfl_flight_desktop_window_capture
	private function captureOperations():WindowHost.WindowFrameCapture
	{
		return {
			enable: () -> {
				if (geometry != null) DesktopWindowAbi.enablePresentationCapture(geometry);
			},
			enableCopy: () -> {
				if (geometry != null) DesktopWindowAbi.enableScreenCopy(geometry);
			},
			size: () -> {
				if (geometry == null) return null;
				final data:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
				if (!DesktopWindowAbi.presentationSize(geometry, data)) return null;
				return {width: record.getInt32(0), height: record.getInt32(4)};
			},
			read: (x, y, width, height, pixels) -> {
				if (geometry == null || pixels == null || pixels.length == 0) return false;
				final data:RecordPointer = #if hl pixels.getData() #else cpp.Pointer.arrayElem(pixels.getData(), 0).ptr #end;
				return DesktopWindowAbi.readPresentationPixels(geometry, x, y, width, height, data, pixels.length);
			}
		};
	}
	#end

	#if openfl_flight_desktop_window_mouse_lock
	private inline function getMouseLock():Bool return DesktopWindowAbi.mouseLock(geometry);
	private inline function setMouseLock(value:Bool):Void DesktopWindowAbi.setMouseLock(geometry, value);
	#end

	#if openfl_flight_desktop_window_controls
	private function alert(message:String, title:String):Void
	{
		final text = Bytes.ofString((title ?? "") + "\x00" + (message ?? ""));
		final data:RecordPointer = #if hl text.getData() #else cpp.Pointer.arrayElem(text.getData(), 0).ptr #end;
		DesktopWindowAbi.alert(geometry, data, text.length);
	}

	// Lime reads back the opacity the window accepted: clamped to [0, 1], or 1 where the backend has none.
	private function getOpacity():Float
		return appWindow == null || !hasOpacity() ? 1.0 : appWindow.opacity;

	private function setOpacity(value:Float):Void
	{
		if (appWindow == null || !hasOpacity()) return;
		final opacity = Math.isNaN(value) ? 1.0 : Math.min(1.0, Math.max(0.0, value));
		if (winitHost != null) flight.App.setWindowOpacity(flight.HostWinit.getWinitHostWindowAppearanceCapability(winitHost), appWindow, opacity);
		else flight.App.setWindowOpacity(flight.HostSdl.getSdlHostWindowAppearanceCapability(sdlHost), appWindow, opacity);
	}

	// Keeps the window above others or lets it go, through Flight's z-order capability, on SDL and Winit alike
	private function setAlwaysOnTop(value:Bool):Void
	{
		if (appWindow == null) return;
		if (winitHost != null) flight.App.setWindowAlwaysOnTop(flight.HostWinit.getWinitHostWindowZOrderCapability(winitHost), appWindow, value);
		else if (sdlHost != null) flight.App.setWindowAlwaysOnTop(flight.HostSdl.getSdlHostWindowZOrderCapability(sdlHost), appWindow, value);
	}

	/**
		Asks for the user's attention through Flight's attention capability: 1 flashes briefly, 2 until the window is
		focused, and 0 stops it. False where there is no window.
	**/
	private function flash(mode:Int):Bool
	{
		if (appWindow == null || (winitHost == null && sdlHost == null)) return false;
		final attention = winitHost != null ? flight.HostWinit.getWinitHostWindowAttentionCapability(winitHost)
			: flight.HostSdl.getSdlHostWindowAttentionCapability(sdlHost);
		flashSerial++;
		switch (mode)
		{
			case 0: flight.App.requestWindowAttention(attention, appWindow, false);
			// SDL 3 asks only for an unfocused window (X11_FlashWindow); Flight's Winit host asks regardless
			case 2: if (winitHost == null || !appWindow.focused) flight.App.requestWindowAttention(attention, appWindow, true);
			default:
				if (winitHost == null) flight.App.flashWindowFrame(attention, appWindow);
				else if (!appWindow.focused)
				{
					// Flight's Winit host has no frame flash (calling it throws), so a brief flash is done as SDL 3 does it
					// on X11 (X11_FlashWindow): the attention request, only on an unfocused window, cleared a second later
					// unless something else has asked since
					flight.App.requestWindowAttention(attention, appWindow, true);
					final serial = flashSerial;
					haxe.Timer.delay(function()
					{
						if (serial == flashSerial && appWindow != null && winitHost != null) flight.App.requestWindowAttention(attention, appWindow, false);
					}, 1000);
				}
		}
		return true;
	}

	private var flashSerial = 0;

	/** Puts the window just above or below `other`, or behind all windows with no `other`, without activating it **/
	private function order(other:FlightDesktopWindowGeometry, above:Bool):Bool
	{
		if (geometry == null || (other != null && other.geometry == null)) return false;
		return DesktopWindowAbi.order(geometry, other == null ? null : other.geometry, above);
	}

	/** Hands moving (0) or resizing from edges (1 top, 2 bottom, 4 left, 8 right) to the window manager **/
	private inline function moveResize(edges:Int):Bool return geometry != null && DesktopWindowAbi.moveResize(geometry, edges);

	private inline function setMouseRect(x:Int, y:Int, width:Int, height:Int):Bool
		return geometry != null && DesktopWindowAbi.mouseRect(geometry, x, y, width, height);

	private inline function setKeyboardGrab(grab:Bool):Bool return geometry != null && DesktopWindowAbi.keyboardGrab(geometry, grab);

	/** Shows a cursor made of RGBA `pixels`, rows `stride` bytes apart, with its hot spot; SDL windows only **/
	private function setCustomCursor(pixels:haxe.io.Bytes, offset:Int, width:Int, height:Int, stride:Int, hotX:Int, hotY:Int):Bool
	{
		if (geometry == null || pixels == null || offset < 0 || offset + stride * (height - 1) + width * 4 > pixels.length) return false;
		final data:RecordPointer = #if hl (pixels.getData() : hl.Bytes).offset(offset) #else cpp.Pointer.arrayElem(pixels.getData(), offset).ptr #end;
		return DesktopWindowAbi.customCursor(geometry, data, width, height, stride, hotX, hotY);
	}

	/** Pushes an event as SDL would queue it, for Lime's suite: see openfl_desktop_window_push_event **/
	private function pushEvent(type:Int, start:Int, length:Int, text:String):Bool
	{
		final bytes = text == null ? haxe.io.Bytes.alloc(1) : haxe.io.Bytes.ofString(text);
		final data:RecordPointer = #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
		return DesktopWindowAbi.pushEvent(geometry, type, start, length, data, text == null ? 0 : bytes.length);
	}

	/** Pushes the application's background and foreground events (0x101 to 0x106), which name no window **/
	public static function pushApplicationEvent(type:Int):Bool return DesktopWindowAbi.pushEvent(null, type, 0, 0, null, 0);

	/** Sets whether the window minimizes on focus loss in exclusive fullscreen (`value` 0 or 1), or applies it again (-1) **/
	private inline function minimizeOnFocusLoss(value:Int):Bool return geometry == null || DesktopWindowAbi.minimizeOnFocusLoss(geometry, value);

	private inline function setAppearance(appearance:Int):Bool return geometry != null && DesktopWindowAbi.setAppearance(geometry, appearance);

	/** Asks an X11 compositor to bypass the window, or leaves it to the compositor; false without an X11 window **/
	private inline function setBypassCompositor(bypass:Bool):Bool return geometry != null && DesktopWindowAbi.setBypassCompositor(geometry, bypass ? 1 : 0);

	/** One value the window or system reports (see openfl_desktop_window_query), or null where it can't be read **/
	private function query(kind:Int):Array<Float>
	{
		if (geometry == null) return null;
		// A byte buffer on both targets, which the native side fills without assuming its alignment
		final out = haxe.io.Bytes.alloc(3 * 8);
		final data:RecordPointer = #if hl out.getData() #else cpp.Pointer.arrayElem(out.getData(), 0).ptr #end;
		final count = DesktopWindowAbi.query(geometry, kind, data, 3);
		return count <= 0 ? null : [for (i in 0...count) out.getDouble(i * 8)];
	}

	// Flight's Winit host fills the opacity slot only on X11, and the slot cannot be queried from C, so
	// this follows Winit's own backend choice: X11 on Linux unless a Wayland display is offered.
	private function hasOpacity():Bool
	{
		if (winitHost == null) return sdlHost != null;
		if (Sys.systemName() != "Linux") return false;
		return Sys.getEnv("WAYLAND_DISPLAY") == null && Sys.getEnv("WAYLAND_SOCKET") == null && Sys.getEnv("DISPLAY") != null;
	}

	private function setTextInputRect(bounds:TextInputRectangle):Void
	{
		if (bounds == null) DesktopWindowAbi.textInputArea(geometry, 0, 0, -1, -1);
		else DesktopWindowAbi.textInputArea(geometry, Std.int(bounds.x), Std.int(bounds.y), Std.int(bounds.width), Std.int(bounds.height));
	}
	#end

	private inline function command(operation:FlightDesktopWindowCommand, first:Int, second:Int):Bool
		return DesktopWindowAbi.command(geometry, operation, first, second);

	private function close():Void
	{
		DesktopWindowAbi.free(geometry);
		geometry = null;
		if (appWindow != null) flight.App.freeAppWindowRef(appWindow);
		appWindow = null;
		sdlHost = null;
		winitHost = null;
	}
}

#if cpp
@:include("openfl_desktop_window.h")
#end
private extern class DesktopWindowAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_window_request_sdl_stencil") #else @:native("openfl_desktop_window_request_sdl_stencil") #end
	static function requestSdlStencil(options:flight.SdlHostOptions):Void;

	#if hl @:hlNative("flight", "openfl_desktop_window_request_sdl_transparent") #else @:native("openfl_desktop_window_request_sdl_transparent") #end
	static function requestSdlTransparent(options:flight.SdlHostOptions):Void;

	#if openfl_flight_desktop_window_without_renderer
	#if hl @:hlNative("flight", "openfl_desktop_window_request_sdl_without_renderer") #else @:native("openfl_desktop_window_request_sdl_without_renderer") #end
	static function requestSdlWithoutRenderer(options:flight.SdlHostOptions):Void;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_open_url") #else @:native("openfl_desktop_open_url") #end
	static function openURL(url:RecordPointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_geometry") #else @:native("openfl_desktop_window_geometry") #end
	static function attach(window:WindowHandle, winit:Bool):GeometryHandle;

	#if openfl_flight_desktop_context_loss
	#if hl @:hlNative("flight", "openfl_desktop_window_watch_wgpu_loss") #else @:native("openfl_desktop_window_watch_wgpu_loss") #end
	static function watchWgpuLoss(geometry:GeometryHandle, state:flight.WgpuRenderState):Void;

	#if hl @:hlNative("flight", "openfl_desktop_window_poll_context_loss") #else @:native("openfl_desktop_window_poll_context_loss") #end
	static function pollContextLoss(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_restore_gl") #else @:native("openfl_desktop_window_restore_gl") #end
	static function restoreGl(geometry:GeometryHandle):Bool;

	#if openfl_flight_test_context_loss
	#if hl @:hlNative("flight", "openfl_desktop_window_force_context_loss") #else @:native("openfl_desktop_window_force_context_loss") #end
	static function forceContextLoss(geometry:GeometryHandle):Bool;
	#end
	#end

	#if openfl_flight_desktop_window_notifications
	#if hl @:hlNative("flight", "openfl_desktop_window_take_notification") #else @:native("openfl_desktop_window_take_notification") #end
	static function takeNotification(geometry:GeometryHandle):Int;
	#end

	#if openfl_flight_desktop_window_drops
	#if hl @:hlNative("flight", "openfl_desktop_window_take_drop") #else @:native("openfl_desktop_window_take_drop") #end
	static function takeDrop(geometry:GeometryHandle, destination:RecordPointer, capacity:Int):Int;
	#elseif openfl_flight_desktop_window_drop_files
	#if hl @:hlNative("flight", "openfl_desktop_window_take_drop_file") #else @:native("openfl_desktop_window_take_drop_file") #end
	static function takeDropFile(geometry:GeometryHandle, destination:RecordPointer, capacity:Int):Int;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_window_read") #else @:native("openfl_desktop_window_read") #end
	static function read(geometry:GeometryHandle, destination:RecordPointer):Bool;

	#if openfl_flight_desktop_screens
	#if hl @:hlNative("flight", "openfl_desktop_window_screens") #else @:native("openfl_desktop_window_screens") #end
	static function screens(geometry:GeometryHandle, destination:RecordPointer, capacity:Int):Int;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_window_resize") #else @:native("openfl_desktop_window_resize") #end
	static function resize(geometry:GeometryHandle, width:Int, height:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_active") #else @:native("openfl_desktop_window_active") #end
	static function active(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_fullscreen") #else @:native("openfl_desktop_window_fullscreen") #end
	static function fullscreen(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_title") #else @:native("openfl_desktop_window_title") #end
	static function title(geometry:GeometryHandle, title:RecordPointer, length:Int):Bool;

	#if openfl_flight_desktop_window_icon
	#if hl @:hlNative("flight", "openfl_desktop_window_set_icon") #else @:native("openfl_desktop_window_set_icon") #end
	static function setIcon(geometry:GeometryHandle, pixels:RecordPointer, length:Int, width:Int, height:Int):Bool;
	#end

	#if openfl_flight_desktop_window_native_handles
	#if hl @:hlNative("flight", "openfl_desktop_window_native_handles") #else @:native("openfl_desktop_window_native_handles") #end
	static function nativeHandles(geometry:GeometryHandle, output:RecordPointer):Bool;
	#end

	#if openfl_flight_desktop_window_capture
	#if hl @:hlNative("flight", "openfl_desktop_window_enable_presentation_capture") #else @:native("openfl_desktop_window_enable_presentation_capture") #end
	static function enablePresentationCapture(geometry:GeometryHandle):Bool;
	#if hl @:hlNative("flight", "openfl_desktop_window_enable_screen_copy") #else @:native("openfl_desktop_window_enable_screen_copy") #end
	static function enableScreenCopy(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_presentation_size") #else @:native("openfl_desktop_window_presentation_size") #end
	static function presentationSize(geometry:GeometryHandle, output:RecordPointer):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_read_presentation_pixels") #else @:native("openfl_desktop_window_read_presentation_pixels") #end
	static function readPresentationPixels(geometry:GeometryHandle, x:Int, y:Int, width:Int, height:Int, output:RecordPointer, length:Int):Bool;
	#end

	#if openfl_flight_desktop_window_mouse_lock
	#if hl @:hlNative("flight", "openfl_desktop_window_mouse_lock") #else @:native("openfl_desktop_window_mouse_lock") #end
	static function mouseLock(geometry:GeometryHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_set_mouse_lock") #else @:native("openfl_desktop_window_set_mouse_lock") #end
	static function setMouseLock(geometry:GeometryHandle, enabled:Bool):Bool;
	#end

	#if openfl_flight_desktop_window_controls


	#if hl @:hlNative("flight", "openfl_desktop_window_text_input_area") #else @:native("openfl_desktop_window_text_input_area") #end
	static function textInputArea(geometry:GeometryHandle, x:Int, y:Int, width:Int, height:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_alert") #else @:native("openfl_desktop_window_alert") #end
	static function alert(geometry:GeometryHandle, text:RecordPointer, length:Int):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_window_command") #else @:native("openfl_desktop_window_command") #end
	static function command(geometry:GeometryHandle, operation:Int, first:Int, second:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_order") #else @:native("openfl_desktop_window_order") #end
	static function order(geometry:GeometryHandle, other:GeometryHandle, above:Bool):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_move_resize") #else @:native("openfl_desktop_window_move_resize") #end
	static function moveResize(geometry:GeometryHandle, edges:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_mouse_rect") #else @:native("openfl_desktop_window_mouse_rect") #end
	static function mouseRect(geometry:GeometryHandle, x:Int, y:Int, width:Int, height:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_push_event") #else @:native("openfl_desktop_window_push_event") #end
	static function pushEvent(geometry:GeometryHandle, type:Int, start:Int, length:Int, text:RecordPointer, textLength:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_custom_cursor") #else @:native("openfl_desktop_window_custom_cursor") #end
	static function customCursor(geometry:GeometryHandle, pixels:RecordPointer, width:Int, height:Int, stride:Int, hotX:Int, hotY:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_minimize_on_focus_loss") #else @:native("openfl_desktop_window_minimize_on_focus_loss") #end
	static function minimizeOnFocusLoss(geometry:GeometryHandle, value:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_keyboard_grab") #else @:native("openfl_desktop_window_keyboard_grab") #end
	static function keyboardGrab(geometry:GeometryHandle, grab:Bool):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_set_appearance") #else @:native("openfl_desktop_window_set_appearance") #end
	static function setAppearance(geometry:GeometryHandle, appearance:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_set_bypass_compositor") #else @:native("openfl_desktop_window_set_bypass_compositor") #end
	static function setBypassCompositor(geometry:GeometryHandle, bypass:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_window_query") #else @:native("openfl_desktop_window_query") #end
	static function query(geometry:GeometryHandle, query:Int, out:RecordPointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_window_geometry_free") #else @:native("openfl_desktop_window_geometry_free") #end
	static function free(geometry:GeometryHandle):Void;
}

#if openfl_flight_desktop_display_modes
#if cpp
@:include("openfl_desktop_display.h")
#end
private extern class DisplayAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_display_count") #else @:native("openfl_desktop_display_count") #end
	static function count(geometry:GeometryHandle):Int;

	#if hl @:hlNative("flight", "openfl_desktop_display_read") #else @:native("openfl_desktop_display_read") #end
	static function read(geometry:GeometryHandle, index:Int, output:RecordPointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_display_mode") #else @:native("openfl_desktop_display_mode") #end
	static function mode(geometry:GeometryHandle, output:RecordPointer):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_set_mode") #else @:native("openfl_desktop_display_set_mode") #end
	static function setMode(geometry:GeometryHandle, width:Int, height:Int, refreshRate:Int, pixelFormat:Int):Bool;
}
#end
#end
