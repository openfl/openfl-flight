package harness.scenarios;

#if sys
// sys-only in stock OpenFL 9.6.0 (`#if (!flash && sys && ...)`): in a browser build their entries report null, as the
// browser overlay holds from stock HTML5
import openfl.events.DNSResolverEvent;
import openfl.events.DeviceRotationEvent;
import openfl.events.FileListEvent;
import openfl.events.GeolocationEvent;
import openfl.events.InvokeEvent;
import openfl.events.NativeProcessExitEvent;
import openfl.events.NativeWindowBoundsEvent;
import openfl.events.NativeWindowDisplayStateEvent;
import openfl.events.OutputProgressEvent;
import openfl.events.ScreenMouseEvent;
import openfl.filesystem.File;
#end
import openfl.events.AccelerometerEvent;
import openfl.events.ActivityEvent;
import openfl.events.AsyncErrorEvent;
import openfl.events.ContextMenuEvent;
import openfl.events.DataEvent;
import openfl.events.DatagramSocketDataEvent;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.EventPhase;
import openfl.events.EventType;
import openfl.events.FocusEvent;
import openfl.events.FullScreenEvent;
import openfl.events.GameInputEvent;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
import openfl.events.NetStatusEvent;
import openfl.events.PermissionEvent;
import openfl.events.ProgressEvent;
import openfl.events.RenderEvent;
import openfl.events.SampleDataEvent;
import openfl.events.SecurityErrorEvent;
import openfl.events.ServerSocketConnectEvent;
import openfl.events.StageOrientationEvent;
import openfl.events.TextEvent;
import openfl.events.TimerEvent;
import openfl.events.TouchEvent;
import openfl.events.UncaughtErrorEvent;
import openfl.events.UncaughtErrorEvents;
import openfl.events.VideoTextureEvent;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;

private typedef EventInput =
{
	var name:String;
	var create:Void->Event;
	var fields:Array<String>;
}

@:access(openfl.events.KeyboardEvent)
@:access(openfl.events.MouseEvent)
@:access(openfl.events.TimerEvent)
@:access(openfl.events.TouchEvent)
@:access(openfl.events.UncaughtErrorEvents)
class EventPublicSurfaceScenario
{
	public static function run():Dynamic
	{
		return {
			constants: testConstants(),
			constructors: testConstructors(),
			strings: testStrings(),
			updateAfterEvent: testUpdateAfterEvent(),
			uncaughtErrorEvents: testUncaughtErrorEvents()
		};
	}

	private static function testConstants():Dynamic
	{
		var typed:EventType<Event> = Event.CHANGE;
		var asString:String = typed;
		var fromString:EventType<Event> = asString;
		#if sys
		var unusualType:EventType<DeviceRotationEvent> = GeolocationEvent.UPDATE;
		#end

		return {
			base: [
				Event.ACTIVATE, Event.ADDED, Event.ADDED_TO_STAGE, Event.CANCEL, Event.CHANGE, Event.CLEAR,
				Event.CLOSING, Event.CLOSE, Event.COMPLETE, Event.CONNECT, Event.CONTEXT3D_CREATE, Event.COPY,
				Event.CUT, Event.DEACTIVATE, Event.ENTER_FRAME, Event.EXIT_FRAME, Event.EXITING,
				Event.FRAME_CONSTRUCTED, Event.FRAME_LABEL, Event.FULLSCREEN, Event.ID3, Event.INIT,
				Event.MOUSE_LEAVE, Event.OPEN, Event.PASTE, Event.REMOVED, Event.REMOVED_FROM_STAGE,
				Event.RENDER, Event.RESIZE, Event.SCROLL, Event.SELECT, Event.SELECT_ALL, Event.SOUND_COMPLETE,
				Event.TAB_CHILDREN_CHANGE, Event.TAB_ENABLED_CHANGE, Event.TAB_INDEX_CHANGE, Event.TEXTURE_READY,
				Event.UNLOAD
			],
			subclasses: {
				accelerometer: [AccelerometerEvent.UPDATE],
				activity: [ActivityEvent.ACTIVITY],
				asyncError: [AsyncErrorEvent.ASYNC_ERROR],
				contextMenu: [ContextMenuEvent.MENU_ITEM_SELECT, ContextMenuEvent.MENU_SELECT],
				data: [DataEvent.DATA, DataEvent.UPLOAD_COMPLETE_DATA],
				datagram: [DatagramSocketDataEvent.DATA],
				deviceRotation: #if sys [DeviceRotationEvent.UPDATE] #else null #end,
				dnsResolver: #if sys [DNSResolverEvent.LOOKUP] #else null #end,
				error: [ErrorEvent.ERROR],
				fileList: #if sys [FileListEvent.DIRECTORY_LISTING, FileListEvent.SELECT_MULTIPLE] #else null #end,
				focus: [FocusEvent.FOCUS_IN, FocusEvent.FOCUS_OUT, FocusEvent.KEY_FOCUS_CHANGE, FocusEvent.MOUSE_FOCUS_CHANGE],
				fullScreen: [FullScreenEvent.FULL_SCREEN, FullScreenEvent.FULL_SCREEN_INTERACTIVE_ACCEPTED],
				gameInput: [GameInputEvent.DEVICE_ADDED, GameInputEvent.DEVICE_REMOVED, GameInputEvent.DEVICE_UNUSABLE],
				geolocation: #if sys [GeolocationEvent.UPDATE] #else null #end,
				httpStatus: [HTTPStatusEvent.HTTP_RESPONSE_STATUS, HTTPStatusEvent.HTTP_STATUS],
				// The standard stream types are sys-only in stock (`#if (haxe4 && sys)`)
				ioError: [IOErrorEvent.IO_ERROR #if sys, IOErrorEvent.STANDARD_OUTPUT_IO_ERROR, IOErrorEvent.STANDARD_ERROR_IO_ERROR #end],
				invoke: #if sys [InvokeEvent.INVOKE] #else null #end,
				keyboard: [KeyboardEvent.KEY_DOWN, KeyboardEvent.KEY_UP],
				mouse: [
					MouseEvent.CLICK, MouseEvent.DOUBLE_CLICK, MouseEvent.MIDDLE_CLICK, MouseEvent.MIDDLE_MOUSE_DOWN,
					MouseEvent.MIDDLE_MOUSE_UP, MouseEvent.MOUSE_DOWN, MouseEvent.MOUSE_MOVE, MouseEvent.MOUSE_OUT,
					MouseEvent.MOUSE_OVER, MouseEvent.MOUSE_UP, MouseEvent.MOUSE_WHEEL, MouseEvent.RELEASE_OUTSIDE,
					MouseEvent.RIGHT_CLICK, MouseEvent.RIGHT_MOUSE_DOWN, MouseEvent.RIGHT_MOUSE_UP,
					MouseEvent.ROLL_OUT, MouseEvent.ROLL_OVER
				],
				nativeProcessExit: #if sys [NativeProcessExitEvent.EXIT] #else null #end,
				nativeWindowBounds: #if sys [
					NativeWindowBoundsEvent.MOVING, NativeWindowBoundsEvent.MOVE,
					NativeWindowBoundsEvent.RESIZING, NativeWindowBoundsEvent.RESIZE
				] #else null #end,
				nativeWindowDisplayState: #if sys [
					NativeWindowDisplayStateEvent.DISPLAY_STATE_CHANGING,
					NativeWindowDisplayStateEvent.DISPLAY_STATE_CHANGE
				] #else null #end,
				netStatus: [NetStatusEvent.NET_STATUS],
				outputProgress: #if sys [OutputProgressEvent.OUTPUT_PROGRESS] #else null #end,
				permission: [PermissionEvent.PERMISSION_STATUS],
				progress: [
					ProgressEvent.PROGRESS, ProgressEvent.SOCKET_DATA
					#if sys, ProgressEvent.STANDARD_OUTPUT_DATA, ProgressEvent.STANDARD_ERROR_DATA #end
				],
				render: [
					RenderEvent.CLEAR_DOM, RenderEvent.RENDER_CAIRO, RenderEvent.RENDER_CANVAS,
					RenderEvent.RENDER_DOM, RenderEvent.RENDER_OPENGL
				],
				sampleData: [SampleDataEvent.SAMPLE_DATA],
				screenMouse: #if sys [
					ScreenMouseEvent.CLICK, ScreenMouseEvent.MOUSE_DOWN, ScreenMouseEvent.MOUSE_UP,
					ScreenMouseEvent.RIGHT_CLICK, ScreenMouseEvent.RIGHT_MOUSE_DOWN, ScreenMouseEvent.RIGHT_MOUSE_UP
				] #else null #end,
				securityError: [SecurityErrorEvent.SECURITY_ERROR],
				serverSocket: [ServerSocketConnectEvent.CONNECT],
				stageOrientation: [StageOrientationEvent.ORIENTATION_CHANGE, StageOrientationEvent.ORIENTATION_CHANGING],
				text: [TextEvent.LINK, TextEvent.TEXT_INPUT],
				timer: [TimerEvent.TIMER, TimerEvent.TIMER_COMPLETE],
				touch: [
					TouchEvent.TOUCH_BEGIN, TouchEvent.TOUCH_END, TouchEvent.TOUCH_MOVE, TouchEvent.TOUCH_OUT,
					TouchEvent.TOUCH_OVER, TouchEvent.TOUCH_ROLL_OUT, TouchEvent.TOUCH_ROLL_OVER, TouchEvent.TOUCH_TAP
				],
				uncaughtError: [UncaughtErrorEvent.UNCAUGHT_ERROR],
				videoTexture: [VideoTextureEvent.RENDER_STATE]
			},
			phase: [cast EventPhase.CAPTURING_PHASE, cast EventPhase.AT_TARGET, cast EventPhase.BUBBLING_PHASE],
			eventType: {
				toString: asString,
				fromStringEquals: fromString == Event.CHANGE,
				equality: typed == Event.CHANGE,
				inequality: typed != Event.COMPLETE,
				unusualGeolocationType: #if sys unusualType #else null #end
			}
		};
	}

	private static function defaultInputs():Array<EventInput>
	{
		return [
			entry("event", () -> new Event("default"), []),
			entry("accelerometer", () -> new AccelerometerEvent("default"), ["timestamp", "accelerationX", "accelerationY", "accelerationZ"]),
			entry("activity", () -> new ActivityEvent("default"), ["activating"]),
			entry("asyncError", () -> new AsyncErrorEvent("default"), ["text", "error", "errorID"]),
			entry("contextMenu", () -> new ContextMenuEvent("default"), ["mouseTarget", "contextMenuOwner", "isMouseTargetInaccessible"]),
			#if sys
			entry("dnsResolver", () -> new DNSResolverEvent("default"), ["host", "resourceRecords"]),
			#end
			entry("data", () -> new DataEvent("default"), ["data"]),
			entry("datagram", () -> new DatagramSocketDataEvent("default"), ["srcAddress", "srcPort", "dstAddress", "dstPort", "data"]),
			#if sys
			entry("deviceRotation", () -> new DeviceRotationEvent("default"), ["timestamp", "roll", "pitch", "yaw", "quaternion"]),
			#end
			entry("error", () -> new ErrorEvent("default"), ["text", "errorID"]),
			#if sys
			entry("fileList", () -> new FileListEvent("default", []), ["files"]),
			#end
			entry("focus", () -> new FocusEvent("default"), ["relatedObject", "shiftKey", "keyCode", "isRelatedObjectInaccessible"]),
			entry("fullScreen", () -> new FullScreenEvent("default"), ["fullScreen", "interactive", "activating"]),
			entry("gameInput", () -> new GameInputEvent("default"), ["device"]),
			#if sys
			entry("geolocation", () -> new GeolocationEvent("default"), [
				"latitude", "longitude", "altitude", "horizontalAccuracy", "verticalAccuracy", "speed", "heading", "timestamp"
			]),
			#end
			entry("httpStatus", () -> new HTTPStatusEvent("default"), ["status", "redirected", "responseURL", "responseHeaders"]),
			entry("ioError", () -> new IOErrorEvent("default"), ["text", "errorID"]),
			#if sys
			entry("invoke", () -> new InvokeEvent("default", false, false, null, []), ["currentDirectory", "arguments", "reason"]),
			#end
			entry("keyboard", () -> new KeyboardEvent("default"), [
				"charCode", "keyCode", "keyLocation", "ctrlKey", "altKey", "shiftKey", "controlKey", "commandKey"
			]),
			entry("mouse", () -> new MouseEvent("default"), [
				"localX", "localY", "relatedObject", "ctrlKey", "altKey", "shiftKey", "buttonDown", "delta",
				"commandKey", "controlKey", "clickCount", "isRelatedObjectInaccessible"
			]),
			#if sys
			entry("nativeProcessExit", () -> new NativeProcessExitEvent("default"), ["exitCode"]),
			#end
			#if sys
			entry("nativeWindowBounds", () -> new NativeWindowBoundsEvent("default"), ["beforeBounds", "afterBounds"]),
			#end
			#if sys
			entry("nativeWindowDisplayState", () -> new NativeWindowDisplayStateEvent("default"), ["beforeDisplayState", "afterDisplayState"]),
			#end
			entry("netStatus", () -> new NetStatusEvent("default"), ["info"]),
			#if sys
			entry("outputProgress", () -> new OutputProgressEvent("default"), ["bytesPending", "bytesTotal"]),
			#end
			entry("permission", () -> new PermissionEvent("default"), ["status"]),
			entry("progress", () -> new ProgressEvent("default"), ["bytesLoaded", "bytesTotal"]),
			entry("render", () -> new RenderEvent("default"), ["objectMatrix", "objectColorTransform", "renderer"]),
			entry("sampleData", () -> new SampleDataEvent("default"), ["data", "position"]),
			#if sys
			entry("screenMouse", () -> new ScreenMouseEvent("default"), [
				"screenX", "screenY", "ctrlKey", "altKey", "shiftKey", "buttonDown", "commandKey", "controlKey"
			]),
			#end
			entry("securityError", () -> new SecurityErrorEvent("default"), ["text", "errorID"]),
			entry("serverSocket", () -> new ServerSocketConnectEvent("default"), ["socket"]),
			entry("stageOrientation", () -> new StageOrientationEvent("default"), ["beforeOrientation", "afterOrientation"]),
			entry("text", () -> new TextEvent("default"), ["text"]),
			entry("timer", () -> new TimerEvent("default"), []),
			entry("touch", () -> new TouchEvent("default"), [
				"touchPointID", "isPrimaryTouchPoint", "localX", "localY", "sizeX", "sizeY", "pressure",
				"relatedObject", "ctrlKey", "altKey", "shiftKey", "commandKey", "controlKey", "timestamp",
				"touchIntent", "samples", "isTouchPointCanceled"
			]),
			entry("uncaughtError", () -> new UncaughtErrorEvent("default"), ["error"]),
			entry("videoTexture", () -> new VideoTextureEvent("default"), ["status", "colorSpace"])
		];
	}

	private static function testConstructors():Dynamic
	{
		var result:Dynamic = {};
		for (input in defaultInputs())
		{
			var event = input.create();
			var fields:Dynamic = {};
			for (field in input.fields) Reflect.setField(fields, field, value(Reflect.field(event, field)));
			Reflect.setField(result, input.name, {
				bubbles: event.bubbles,
				cancelable: event.cancelable,
				fields: fields
			});
		}
		#if !sys
		for (name in ["dnsResolver", "deviceRotation", "fileList", "geolocation", "invoke", "nativeProcessExit", "nativeWindowBounds", "nativeWindowDisplayState", "outputProgress", "screenMouse"]) Reflect.setField(result, name, null);
		#end

		#if sys
		var fileList:Array<File> = [];
		var fileListEvent = new FileListEvent("files", fileList);
		#end
		var data = new ByteArray();
		data.writeByte(7);
		var datagram = new DatagramSocketDataEvent("data", false, false, "source", 1, "destination", 2, data);
		var info:Dynamic = {code: "test"};
		var net = new NetStatusEvent("net", false, false, info);
		var sampleA = new SampleDataEvent("sample");
		var sampleB = new SampleDataEvent("sample");
		var httpA = new HTTPStatusEvent("http");
		var httpB = new HTTPStatusEvent("http");
		var mutable = new DataEvent("data");
		mutable.data = "changed";

		Reflect.setField(result, "ownership", {
			fileListRetained: #if sys fileListEvent.files == fileList #else null #end,
			datagramDataRetained: datagram.data == data,
			netInfoRetained: net.info == info,
			sampleDataDistinct: sampleA.data != sampleB.data,
			sampleDataEndian: Std.string(sampleA.data.endian),
			httpHeadersDistinct: httpA.responseHeaders != httpB.responseHeaders,
			httpHeadersInitiallyEmpty: httpA.responseHeaders != null && httpA.responseHeaders.length == 0,
			mutableData: mutable.data
		});
		return result;
	}

	private static function testStrings():Dynamic
	{
		var result:Dynamic = {};
		for (input in defaultInputs())
		{
			var event = input.create();
			Reflect.setField(result, input.name, event.toString());
		}
		#if !sys
		for (name in ["dnsResolver", "deviceRotation", "fileList", "geolocation", "invoke", "nativeProcessExit", "nativeWindowBounds", "nativeWindowDisplayState", "outputProgress", "screenMouse"]) Reflect.setField(result, name, null);
		#end
		var formatted = new DataEvent("quoted", true, true, "some text");
		Reflect.setField(result, "formatToString", formatted.formatToString("CustomEvent", "type", "bubbles", "cancelable", "data"));
		return result;
	}

	private static function testUpdateAfterEvent():Dynamic
	{
		var keyboard = new KeyboardEvent("keyboard", false, true);
		var mouse = new MouseEvent("mouse", true, true);
		var timer = new TimerEvent("timer", false, true);
		var touch = new TouchEvent("touch", true, true);
		keyboard.preventDefault();
		mouse.preventDefault();
		timer.preventDefault();
		touch.preventDefault();
		var before = updateFlags(keyboard, mouse, timer, touch);
		keyboard.updateAfterEvent();
		mouse.updateAfterEvent();
		timer.updateAfterEvent();
		touch.updateAfterEvent();
		var after = updateFlags(keyboard, mouse, timer, touch);
		var keyboardClone:KeyboardEvent = cast keyboard.clone();
		var mouseClone:MouseEvent = cast mouse.clone();
		var timerClone:TimerEvent = cast timer.clone();
		var touchClone:TouchEvent = cast touch.clone();

		return {
			before: before,
			after: after,
			cancellationPreserved: [
				keyboard.isDefaultPrevented(), mouse.isDefaultPrevented(), timer.isDefaultPrevented(), touch.isDefaultPrevented()
			],
			cloneFlagsReset: [
				!keyboardClone.__updateAfterEventFlag, !mouseClone.__updateAfterEventFlag,
				!timerClone.__updateAfterEventFlag, !touchClone.__updateAfterEventFlag
			]
		};
	}

	private static function testUncaughtErrorEvents():Dynamic
	{
		var events = new UncaughtErrorEvents();
		var listener = function(_:UncaughtErrorEvent):Void {};
		var otherListener = function(_:Event):Void {};
		var initial = events.__enabled;
		#if harness_compare
		events.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, listener);
		if (events.__enabled != initial) throw "Removing an absent uncaught error listener changed the dispatcher state";
		#end
		events.addEventListener(Event.CHANGE, otherListener);
		var afterOtherAdd = events.__enabled;
		events.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, listener);
		var afterUncaughtAdd = events.__enabled;
		events.removeEventListener(Event.CHANGE, otherListener);
		var afterOtherRemove = events.__enabled;
		var lastRemoveThrows = false;
		try
		{
			events.removeEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, listener);
		}
		catch (_:Dynamic)
		{
			lastRemoveThrows = true;
		}
		#if harness_compare
		if (events.hasEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR)) throw "The last uncaught error listener was retained";
		#end
		var afterUncaughtRemove = events.__enabled;

		return {
			initial: initial,
			afterOtherAdd: afterOtherAdd,
			afterUncaughtAdd: afterUncaughtAdd,
			afterOtherRemove: afterOtherRemove,
			afterUncaughtRemove: afterUncaughtRemove,
			lastRemoveThrows: lastRemoveThrows
		};
	}

	private static function updateFlags(keyboard:KeyboardEvent, mouse:MouseEvent, timer:TimerEvent, touch:TouchEvent):Array<Bool>
	{
		return [
			keyboard.__updateAfterEventFlag, mouse.__updateAfterEventFlag,
			timer.__updateAfterEventFlag, touch.__updateAfterEventFlag
		];
	}

	private static function entry(name:String, create:Void->Event, fields:Array<String>):EventInput
	{
		return {name: name, create: create, fields: fields};
	}

	private static function value(input:Dynamic):Dynamic
	{
		// A literal null: a JavaScript field left undefined would drop the key from the fixture
		if (input == null) return null;
		if ((input is String) || (input is Bool) || (input is Int)) return input;
		if ((input is Float)) return Math.isNaN(input) ? "NaN" : input;
		if (Reflect.hasField(input, "endian") && Reflect.hasField(input, "position") && Reflect.hasField(input, "length"))
		{
			var bytes:ByteArray = cast input;
			return {kind: "ByteArray", length: bytes.length, position: bytes.position, endian: Std.string(bytes.endian)};
		}
		if ((input is Array)) return {kind: "Array", length: (cast input : Array<Dynamic>).length};
		if ((input is Rectangle))
		{
			var rectangle:Rectangle = cast input;
			return {kind: "Rectangle", x: rectangle.x, y: rectangle.y, width: rectangle.width, height: rectangle.height};
		}
		var type = Type.getClass(input);
		return {kind: type == null ? null : Type.getClassName(type)};
	}
}
