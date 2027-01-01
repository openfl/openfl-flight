package harness.scenarios;

#if sys
// sys-only in stock OpenFL 9.6.0 (`#if (!flash && sys && ...)`): in a browser build their cases report null, as the browser
// overlay holds from stock HTML5
import openfl.display.NativeWindowDisplayState;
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
import openfl.net.dns.ARecord;
#end
import openfl.display.Sprite;
import openfl.display.StageOrientation;
import openfl.events.AccelerometerEvent;
import openfl.events.ActivityEvent;
import openfl.events.AsyncErrorEvent;
import openfl.events.ContextMenuEvent;
import openfl.events.DataEvent;
import openfl.events.DatagramSocketDataEvent;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.events.FocusEvent;
import openfl.events.GameInputEvent;
import openfl.events.HTTPStatusEvent;
import openfl.events.IOErrorEvent;
import openfl.events.MouseEvent;
import openfl.events.NetStatusEvent;
import openfl.events.PermissionEvent;
import openfl.events.SampleDataEvent;
import openfl.events.SecurityErrorEvent;
import openfl.events.ServerSocketConnectEvent;
import openfl.events.StageOrientationEvent;
import openfl.events.TextEvent;
import openfl.events.TimerEvent;
import openfl.events.TouchEvent;
import openfl.events.UncaughtErrorEvent;
import openfl.events.VideoTextureEvent;
#if sys
import openfl.geom.Rectangle;
#end
import openfl.permissions.PermissionStatus;
import openfl.utils.ByteArray;

private typedef CloneInput =
{
	var name:String;
	var create:Void->Event;
	var fields:Array<String>;
}

class EventCloneInventoryScenario
{
	public static function run():Dynamic
	{
		var related = new Sprite();
		var bytes = new ByteArray();
		bytes.writeByte(7);
		#if sys
		var quaternion:Array<Float> = [1, 2, 3, 4];
		#end
		#if sys
		var record = new ARecord();
		record.name = "record";
		#end
		var info:Dynamic = {code: "ok"};
		#if sys
		var before = new Rectangle(1, 2, 3, 4);
		var after = new Rectangle(5, 6, 7, 8);
		#end
		var dynamicError:Dynamic = {message: "boom"};
		var cases:Array<CloneInput> = [
			{name: "accelerometer", create: () -> new AccelerometerEvent("sample", true, true, 1.5, 2.5, 3.5, 4.5), fields: ["timestamp", "accelerationX", "accelerationY", "accelerationZ"]},
			{name: "activity", create: () -> new ActivityEvent("activity", true, true, true), fields: ["activating"]},
			{name: "asyncError", create: () -> new AsyncErrorEvent("async", true, true, "text", dynamicError), fields: ["text", "error"]},
			{name: "contextMenu", create: () -> new ContextMenuEvent("menu", true, true, related, related), fields: ["mouseTarget", "contextMenuOwner"]},
			#if sys
			{name: "dnsResolver", create: () -> new DNSResolverEvent("dns", true, true, "host", [record]), fields: ["host", "resourceRecords"]},
			#end
			{name: "data", create: () -> new DataEvent("data", true, true, "payload"), fields: ["data"]},
			{name: "datagram", create: () -> new DatagramSocketDataEvent("datagram", true, true, "src", 10, "dst", 20, bytes), fields: ["srcAddress", "srcPort", "dstAddress", "dstPort", "data"]},
			#if sys
			{name: "deviceRotation", create: () -> new DeviceRotationEvent("rotation", true, true, 1.5, 2.5, 3.5, 4.5, quaternion), fields: ["timestamp", "roll", "pitch", "yaw", "quaternion"]},
			#end
			{name: "error", create: () -> new ErrorEvent("error", true, true, "text", 12), fields: ["text", "errorID"]},
			#if sys
			{name: "fileList", create: () -> new FileListEvent("files", [], true, true), fields: ["files"]},
			#end
			{name: "focus", create: () -> new FocusEvent("focus", true, true, related, true, 9), fields: ["relatedObject", "shiftKey", "keyCode"]},
			{name: "gameInput", create: () -> new GameInputEvent("game", true, true, null), fields: ["device"]},
			#if sys
			{name: "geolocation", create: () -> new GeolocationEvent("geo", true, true, 1, 2, 3, 4, 5, 6, 7, 8), fields: ["latitude", "longitude", "altitude", "horizontalAccuracy", "verticalAccuracy", "speed", "heading", "timestamp"]},
			#end
			{name: "httpStatus", create: () -> new HTTPStatusEvent("http", true, true, 302, true), fields: ["status", "redirected", "responseURL", "responseHeaders"]},
			{name: "ioError", create: () -> new IOErrorEvent("io", true, true, "text", 13), fields: ["text", "errorID"]},
			#if sys
			{name: "invoke", create: () -> new InvokeEvent("invoke", true, true, null, ["a", "b"]), fields: ["currentDirectory", "arguments", "reason"]},
			#end
			{name: "mouse", create: () -> new MouseEvent("mouse", true, true, 3, 4, related, true, true, true, true, 5, true, true, 2), fields: ["localX", "localY", "clickCount", "__updateAfterEventFlag"]},
			#if sys
			{name: "nativeProcessExit", create: () -> new NativeProcessExitEvent("exit", true, true, 14), fields: ["exitCode"]},
			#end
			#if sys
			{name: "nativeWindowBounds", create: () -> new NativeWindowBoundsEvent("bounds", true, true, before, after), fields: ["beforeBounds", "afterBounds"]},
			#end
			#if sys
			{name: "nativeWindowDisplayState", create: () -> new NativeWindowDisplayStateEvent("state", true, true, NativeWindowDisplayState.NORMAL, NativeWindowDisplayState.MAXIMIZED), fields: ["beforeDisplayState", "afterDisplayState"]},
			#end
			{name: "netStatus", create: () -> new NetStatusEvent("net", true, true, info), fields: ["info"]},
			#if sys
			{name: "outputProgress", create: () -> new OutputProgressEvent("output", true, true, 15, 16), fields: ["bytesPending", "bytesTotal"]},
			#end
			{name: "permission", create: () -> new PermissionEvent("permission", true, true, PermissionStatus.GRANTED), fields: ["status"]},
			{name: "sampleData", create: () -> new SampleDataEvent("sample", true, true), fields: ["data", "position"]},
			#if sys
			{name: "screenMouse", create: () -> new ScreenMouseEvent("screen", true, true, 17, 18, true, true, true, true, true, true), fields: ["screenX", "screenY", "ctrlKey", "altKey", "shiftKey", "buttonDown", "commandKey", "controlKey"]},
			#end
			{name: "securityError", create: () -> new SecurityErrorEvent("security", true, true, "text", 19), fields: ["text", "errorID"]},
			{name: "serverSocket", create: () -> new ServerSocketConnectEvent("server", true, true, null), fields: ["socket"]},
			{name: "stageOrientation", create: () -> new StageOrientationEvent("orientation", true, true, StageOrientation.DEFAULT, StageOrientation.ROTATED_LEFT), fields: ["beforeOrientation", "afterOrientation"]},
			{name: "text", create: () -> new TextEvent("text", true, true, "payload"), fields: ["text"]},
			{name: "timer", create: () -> new TimerEvent("timer", true, true), fields: []},
			{name: "touch", create: () -> new TouchEvent("touch", true, true, 20, true, 21, 22, 23, 24, 0.5, related, true, true, true, true, true, 25, "intent", bytes, true), fields: ["touchPointID", "isPrimaryTouchPoint", "localX", "localY", "sizeX", "sizeY", "pressure", "relatedObject", "ctrlKey", "altKey", "shiftKey", "commandKey", "controlKey", "timestamp", "touchIntent", "samples", "isTouchPointCanceled", "__updateAfterEventFlag"]},
			{name: "uncaughtError", create: () -> new UncaughtErrorEvent("uncaught", true, true, dynamicError), fields: ["error"]},
			{name: "videoTexture", create: () -> new VideoTextureEvent("video", true, true, "ready", "bt709"), fields: ["status", "colorSpace"]}
		];

		var result:Dynamic = {};
		for (entry in cases)
		{
			var event = entry.create();
			if (entry.name == "sampleData")
			{
				Reflect.setField(event, "data", bytes);
				Reflect.setField(event, "position", 26);
			}
			if (entry.name == "httpStatus")
			{
				Reflect.setField(event, "responseURL", "https://example.test/");
				Reflect.setField(event, "responseHeaders", [{name: "x", value: "y"}]);
			}
			var target = new Sprite();
			var current = new Sprite();
			target.x = 8;
			current.y = 6;
			current.addChild(target);
			current.addEventListener(event.type, _ -> {});
			if (event is MouseEvent) (cast event : MouseEvent).updateAfterEvent();
			if (event is TouchEvent) (cast event : TouchEvent).updateAfterEvent();
			target.dispatchEvent(event);
			var clone:Event = event.clone();
			var fields:Dynamic = {};
			for (field in entry.fields)
			{
				Reflect.setField(fields, field, fieldState(Reflect.field(event, field), Reflect.field(clone, field)));
			}
			if (event is MouseEvent || event is TouchEvent)
			{
				final fresh = entry.create();
				for (coordinate in ["stageX", "stageY"])
				{
					Reflect.setField(fields, coordinate, {
						original: Reflect.field(event, coordinate),
						cloneMatchesConstructor: Reflect.field(clone, coordinate) == Reflect.field(fresh, coordinate)
					});
				}
			}
			Reflect.setField(result, entry.name, {
				cloneClass: Type.getClassName(Type.getClass(clone)),
				metadata: {
					targetCopied: clone.target == target,
					currentTargetCopied: clone.currentTarget == current,
					phase: cast clone.eventPhase
				},
				fields: fields
			});
		}
		#if !sys
		for (name in ["dnsResolver", "deviceRotation", "fileList", "geolocation", "invoke", "nativeProcessExit", "nativeWindowBounds", "nativeWindowDisplayState", "outputProgress", "screenMouse"]) Reflect.setField(result, name, null);
		#end
		return result;
	}

	private static function fieldState(original:Dynamic, clone:Dynamic):Dynamic
	{
		if (original == null || (original is String) || (original is Bool) || (original is Int) || (original is Float))
		{
			return {original: original, clone: clone};
		}
		return {
			sameReference: original == clone,
			originalClass: className(original),
			cloneClass: className(clone)
		};
	}

	private static function className(value:Dynamic):String
	{
		var type = Type.getClass(value);
		return type == null ? null : Type.getClassName(type);
	}
}
