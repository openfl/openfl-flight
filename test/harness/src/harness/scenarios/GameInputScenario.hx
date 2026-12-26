package harness.scenarios;

#if harness_compare
import lime._internal.flight.GamepadHost.GamepadInputEvent;
#if openfl_flight_desktop_gamepad
import lime._internal.flight.GamepadHost;
#elseif (js && flight_esm)
import flight.esm.Signals as FlightSignals;
#else
import flight.Signals as FlightSignals;
#end
#end
import openfl.events.Event;
import openfl.events.GameInputEvent;
import openfl.ui.GameInput;
import openfl.ui.GameInputControl;
import openfl.ui.GameInputDevice;
import openfl.utils.ByteArray;

class GameInputScenario
{
	public static function run():Dynamic
	{
		#if (harness_compare && openfl_flight_desktop_gamepad)
		final release = GamepadHost.events.subscribe(@:privateAccess GameInput.__onHostGamepad);
		var result:Dynamic;
		try result = exercise(release != null) catch (error:Dynamic)
		{
			for (id in [2, 5, 9]) @:privateAccess GamepadHost.disconnect(id);
			release();
			throw error;
		}
		release();
		return result;
		#elseif harness_compare
		return exercise(@:privateAccess GameInput.__flightInputManager != null);
		#else
		return exercise(true);
		#end
	}

	private static function exercise(hostAttachedBeforeInstance:Bool):Dynamic
	{
		var input = new GameInput();
		var addedCount = 0;
		var removedCount = 0;
		var addedDevices:Array<GameInputDevice> = [];
		var removedDevices:Array<GameInputDevice> = [];
		input.addEventListener(GameInputEvent.DEVICE_ADDED, function(event:GameInputEvent):Void
		{
			addedCount++;
			addedDevices.push(event.device);
		});
		input.addEventListener(GameInputEvent.DEVICE_REMOVED, function(event:GameInputEvent):Void
		{
			removedCount++;
			removedDevices.push(event.device);
		});

		var initial = {
			isSupported: GameInput.isSupported,
			numDevices: GameInput.numDevices,
			negativeDeviceIsNull: GameInput.getDeviceAt(-1) == null,
			missingDeviceIsNull: GameInput.getDeviceAt(0) == null
		};

		#if harness_compare
		dispatch(Connect({id: 2, name: "Harness Gamepad", guid: null}));
		var device = GameInput.getDeviceAt(0);
		#else
		var device = @:privateAccess new GameInputDevice("2", "Harness Gamepad");
		@:privateAccess GameInput.__deviceList.push(device);
		@:privateAccess GameInput.numDevices = 1;
		input.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_ADDED, true, false, device));
		#end

		#if harness_compare
		dispatch(Connect({id: 5, name: "Second Gamepad", guid: null}));
		var secondDevice = GameInput.getDeviceAt(1);
		#else
		var secondDevice = @:privateAccess new GameInputDevice("5", "Second Gamepad");
		@:privateAccess GameInput.__deviceList.push(secondDevice);
		@:privateAccess GameInput.numDevices = 2;
		input.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_ADDED, true, false, secondDevice));
		#end

		var enabledBefore = device.enabled;
		var sampleIntervalBefore = device.sampleInterval;
		device.enabled = true;
		device.sampleInterval = 16;
		var axis = device.getControlAt(0);
		var button = device.getControlAt(6);
		var axisChanges = 0;
		var buttonChanges = 0;
		var buttonValues:Array<Float> = [];
		axis.addEventListener(Event.CHANGE, function(_:Event):Void axisChanges++);
		button.addEventListener(Event.CHANGE, function(_:Event):Void {
			buttonChanges++;
			buttonValues.push(button.value);
		});

		#if harness_compare
		dispatch(Axis(2, 0, 0.5), 10);
		dispatch(Button(2, 0, true), 11);
		dispatch(Button(2, 0, false), 12);
		#else
		@:privateAccess axis.value = 0.5;
		axis.dispatchEvent(new Event(Event.CHANGE));
		@:privateAccess button.value = 1;
		button.dispatchEvent(new Event(Event.CHANGE));
		@:privateAccess button.value = 0;
		button.dispatchEvent(new Event(Event.CHANGE));
		#end

		var replayedAddedCount = 0;
		var replayInput = new GameInput();
		replayInput.addEventListener(GameInputEvent.DEVICE_ADDED, function(_:GameInputEvent):Void replayedAddedCount++);
		var numDevicesWhileConnected = GameInput.numDevices;
		var enumeration = {
			firstDeviceMatches: GameInput.getDeviceAt(0) == device,
			firstName: device.name,
			missingDeviceIsNull: GameInput.getDeviceAt(2) == null,
			numDevices: numDevicesWhileConnected,
			secondDeviceMatches: GameInput.getDeviceAt(1) == secondDevice,
			secondName: secondDevice.name
		};
		var cachingDoesNotThrow = doesNotThrow(function()
		{
			device.startCachingSamples(2, null);
			device.stopCachingSamples();
			return null;
		});

		#if harness_compare
		dispatch(Disconnect(2));
		#else
		@:privateAccess GameInput.__deviceList.remove(device);
		@:privateAccess GameInput.numDevices = 1;
		input.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_REMOVED, true, false, device));
		#end
		var afterFirstDisconnect = {
			firstRemoved: removedDevices[0] == device,
			numDevices: GameInput.numDevices,
			remainingDeviceMatches: GameInput.getDeviceAt(0) == secondDevice
		};

		#if harness_compare
		dispatch(Disconnect(5));
		#else
		@:privateAccess GameInput.__deviceList.remove(secondDevice);
		@:privateAccess GameInput.numDevices = 0;
		input.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_REMOVED, true, false, secondDevice));
		#end

		var event = new GameInputEvent(GameInputEvent.DEVICE_ADDED, true, false, device);
		var clone = event.clone();
		var samples = new ByteArray();
		var regularAddedCount = addedCount;
		var regularReplayedAddedCount = replayedAddedCount;

		#if harness_compare
		dispatch(Axis(9, 2, 0.4), 20);
		var unknownDevice = GameInput.getDeviceAt(0);
		var unknownAddedAfterAxis = addedCount - regularAddedCount;
		dispatch(Connect({id: 9, name: "Late Gamepad", guid: null}));
		var unknownAddedAfterConnect = addedCount - regularAddedCount;
		dispatch(Disconnect(9));
		#else
		var unknownDevice = @:privateAccess new GameInputDevice("9", "Late Gamepad");
		@:privateAccess GameInput.__deviceList.push(unknownDevice);
		@:privateAccess GameInput.numDevices = 1;
		var unknownAddedAfterAxis = addedCount - regularAddedCount;
		input.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_ADDED, true, false, unknownDevice));
		var unknownAddedAfterConnect = addedCount - regularAddedCount;
		@:privateAccess GameInput.__deviceList.remove(unknownDevice);
		@:privateAccess GameInput.numDevices = 0;
		input.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_REMOVED, true, false, unknownDevice));
		#end

		return {
			hostAttachedBeforeInstance: hostAttachedBeforeInstance,
			constants: {
				deviceAdded: Std.string(GameInputEvent.DEVICE_ADDED),
				deviceRemoved: Std.string(GameInputEvent.DEVICE_REMOVED),
				deviceUnusable: Std.string(GameInputEvent.DEVICE_UNUSABLE),
				maxBufferSize: GameInputDevice.MAX_BUFFER_SIZE
			},
			initial: initial,
			enumeration: enumeration,
			device: {
				addedCount: regularAddedCount,
				addedFirstMatches: addedDevices[0] == device,
				addedSecondMatches: addedDevices[1] == secondDevice,
				axisChanges: axisChanges,
				axisDeviceMatches: axis.device == device,
				axisID: axis.id,
				axisRange: [axis.minValue, axis.maxValue],
				axisValue: axis.value,
				buttonChanges: buttonChanges,
				buttonDeviceMatches: button.device == device,
				buttonID: button.id,
				buttonRange: [button.minValue, button.maxValue],
				buttonValue: button.value,
				buttonValues: buttonValues,
				cachedSamples: device.getCachedSamples(samples),
				cachedSamplesAppend: device.getCachedSamples(samples, true),
				cachingDoesNotThrow: cachingDoesNotThrow,
				enabledAfter: device.enabled,
				enabledBefore: enabledBefore,
				id: device.id,
				name: device.name,
				negativeControlIsNull: device.getControlAt(-1) == null,
				numControls: device.numControls,
				numDevicesWhileConnected: numDevicesWhileConnected,
				outOfRangeControlIsNull: device.getControlAt(device.numControls) == null,
				replayedAddedCount: regularReplayedAddedCount,
				sampleIntervalAfter: device.sampleInterval,
				sampleIntervalBefore: sampleIntervalBefore
			},
			unknownDeviceEventOrder: {
				addedAfterAxis: unknownAddedAfterAxis,
				addedAfterConnect: unknownAddedAfterConnect,
				id: unknownDevice.id,
				name: unknownDevice.name
			},
			disconnect: {
				afterFirst: afterFirstDisconnect,
				deviceIsGone: GameInput.getDeviceAt(0) == null,
				numDevices: GameInput.numDevices,
				removedCount: removedCount,
				removedSecondMatches: removedDevices[1] == secondDevice
			},
			event: {
				bubbles: event.bubbles,
				cloneDeviceMatches: clone.device == device,
				cloneType: clone.type,
				type: event.type
			}
		};
	}

	#if harness_compare
	private static function dispatch(event:GamepadInputEvent, timeStamp:Float = 0):Void
	{
		#if openfl_flight_desktop_gamepad
		switch (event)
		{
			case Connect(device): @:privateAccess GamepadHost.connect(device);
			case Disconnect(id): @:privateAccess GamepadHost.disconnect(id);
			default: GamepadHost.events.dispatch(event);
		}
		#else
		final manager = @:privateAccess GameInput.__flightInputManager;
		switch (event)
		{
			case Connect(device):
				FlightSignals.emitSignal(manager.onGamepadConnect, {gamepad: device.id, id: device.name, mapping: "standard"});
			case Disconnect(id):
				FlightSignals.emitSignal(manager.onGamepadDisconnect, {gamepad: id, id: "", mapping: "standard"});
			case Axis(id, axis, value):
				FlightSignals.emitSignal(manager.onGamepadAxisMove, {axis: axis, gamepad: id, timeStamp: timeStamp, value: value});
			case Button(id, button, down):
				if (down) FlightSignals.emitSignal(manager.onGamepadButtonDown, {button: button, gamepad: id, timeStamp: timeStamp, value: 0.25});
				else FlightSignals.emitSignal(manager.onGamepadButtonUp, {button: button, gamepad: id, timeStamp: timeStamp, value: 0.75});
			case Sensor(_, _, _, _, _), Touchpad(_, _, _, _, _):
				// Lime 8.4's motion sensors and touchpads have no web input signal, nor any OpenFL GameInput API
			case Reset:
		}
		#end
	}
	#end

	private static function doesNotThrow(operation:Void->Dynamic):Bool
	{
		try
		{
			operation();
			return true;
		}
		catch (_:Dynamic)
		{
			return false;
		}
	}
}
