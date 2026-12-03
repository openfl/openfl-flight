package openfl.display;

#if !flash
#if openfl_flight_web
import flight.esm.Interaction as FlightInteraction;
import flight.esm.Node as FlightNode;
import flight.esm.Signals as FlightSignals;
import flight.esm.types.interaction.Types.PointerEventData as FlightPointerEventData;
#elseif openfl_flight_native_host
import openfl.display._internal.FlightDesktopDisplayNodes;
#else
import flight.Interaction as FlightInteraction;
import flight.Node as FlightNode;
import flight.Signals as FlightSignals;
import flight.types.PointerEventData as FlightPointerEventData;
#end
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.events.MouseEvent;
import openfl.media.SoundTransform;
import openfl.ui.MouseCursor;

/**
	The SimpleButton class lets you control all instances of button symbols in
	a SWF file.

	In Flash Professional, you can give a button an instance name in the
	Property inspector. SimpleButton instance names are displayed in the Movie
	Explorer and in the Insert Target Path dialog box in the Actions panel.
	After you create an instance of a button in Flash Professional, you can use
	the methods and properties of the SimpleButton class to manipulate buttons
	with Haxe.

	In Haxe, you use the `new SimpleButton()` constructor to create a
	SimpleButton instance.

	The SimpleButton class inherits from the InteractiveObject class.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.MovieClip)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Stage)
@:access(openfl.geom.Matrix)
@:access(openfl.geom.Rectangle)
class SimpleButton extends InteractiveObject
{
	/**
		Specifies a display object that is used as the visual object for the
		button "Down" state  - the state that the button is in when the user
		selects the `hitTestState` object.
	**/
	public var downState(get, set):DisplayObject;

	/**
		A Boolean value that specifies whether a button is enabled. When a button
		is disabled (the enabled property is set to `false`), the
		button is visible but cannot be clicked. The default value is
		`true`. This property is useful if you want to disable part of
		your navigation; for example, you might want to disable a button in the
		currently displayed page so that it can't be clicked and the page cannot
		be reloaded.

		**Note:** To prevent mouseClicks on a button, set both the
		`enabled` and `mouseEnabled` properties to
		`false`.
	**/
	public var enabled(#if openfljs get #else default #end, set):Bool;

	/**
		Specifies a display object that is used as the hit testing object for the
		button. For a basic button, set the `hitTestState` property to
		the same display object as the `overState` property. If you do
		not set the `hitTestState` property, the SimpleButton is
		inactive — it does not respond to user input events.
	**/
	public var hitTestState(get, set):DisplayObject;

	/**
		Specifies a display object that is used as the visual object for the
		button over state — the state that the button is in when the pointer is
		positioned over the button.
	**/
	public var overState(get, set):DisplayObject;

	/**
		The SoundTransform object assigned to this button. A SoundTransform object
		includes properties for setting volume, panning, left speaker assignment,
		and right speaker assignment. This SoundTransform object applies to all
		states of the button. This SoundTransform object affects only embedded
		sounds.
	**/
	public var soundTransform(get, set):SoundTransform;

	/**
		Indicates whether other display objects that are SimpleButton or MovieClip
		objects can receive user input release events. The
		`trackAsMenu` property lets you create menus. You can set the
		`trackAsMenu` property on any SimpleButton or MovieClip object.
		If the `trackAsMenu` property does not exist, the default
		behavior is `false`.

		You can change the `trackAsMenu` property at any time; the
		modified button immediately takes on the new behavior.
	**/
	public var trackAsMenu:Bool;

	/**
		Specifies a display object that is used as the visual object for the
		button up state — the state that the button is in when the pointer is
		not positioned over the button.
	**/
	public var upState(get, set):DisplayObject;

	/**
		A Boolean value that, when set to `true`, indicates whether the
		hand cursor is shown when the pointer rolls over a button. If this
		property is set to `false`, the arrow pointer cursor is
		displayed instead. The default is `true`.

		You can change the `useHandCursor` property at any time; the
		modified button immediately uses the new cursor behavior.
	**/
	public var useHandCursor(#if openfljs get #else default #end, set):Bool;

	#if openfljs
	private var __enabled:Bool;
	private var __useHandCursor:Bool;
	#end

	@:noCompletion private static var __constructor:SimpleButton->Void;

	@:noCompletion private var __currentState(default, set):DisplayObject;
	@:noCompletion private var __downState:DisplayObject;
	@:noCompletion private var __hitTestState:DisplayObject;
	@:noCompletion private var __ignoreEvent:Bool;
	@:noCompletion private var __overState:DisplayObject;
	@:noCompletion private var __soundTransform:SoundTransform;
	@:noCompletion private var __upState:DisplayObject;

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperties(SimpleButton.prototype, {
			"downState": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_downState (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_downState (v); }")
			},
			"hitTestState": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_hitTestState (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_hitTestState (v); }")
			},
			"overState": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_overState (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_overState (v); }")
			},
			"soundTransform": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_soundTransform (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_soundTransform (v); }")
			},
			"upState": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_upState (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_upState (v); }")
			},
		});
	}
	#end

	/**
		Creates a new SimpleButton instance. Any or all of the display objects
		that represent the various button states can be set as parameters in the
		constructor.

		@param upState      The initial value for the SimpleButton up state.
		@param overState    The initial value for the SimpleButton over state.
		@param downState    The initial value for the SimpleButton down state.
		@param hitTestState The initial value for the SimpleButton hitTest state.
	**/
	public function new(upState:DisplayObject = null, overState:DisplayObject = null, downState:DisplayObject = null, hitTestState:DisplayObject = null)
	{
		super();

		enabled = true;
		trackAsMenu = false;
		useHandCursor = true;

		__upState = (upState != null) ? upState : new DisplayObject();
		__overState = overState;
		__downState = downState;
		this.hitTestState = (hitTestState != null) ? hitTestState : new DisplayObject();

		addEventListener(MouseEvent.MOUSE_DOWN, __this_onMouseDown);
		addEventListener(MouseEvent.MOUSE_OUT, __this_onMouseOut);
		addEventListener(MouseEvent.MOUSE_OVER, __this_onMouseOver);
		addEventListener(MouseEvent.MOUSE_UP, __this_onMouseUp);
		#if !openfl_flight_native_host
		var signals = FlightInteraction.enableInteractionSignals(__flightNode);
		FlightSignals.connectSignal(signals.onPointerDown, __flight_onPointerDown);
		FlightSignals.connectSignal(signals.onPointerOut, __flight_onPointerOut);
		FlightSignals.connectSignal(signals.onPointerOver, __flight_onPointerOver);
		FlightSignals.connectSignal(signals.onPointerUp, __flight_onPointerUp);
		#end

		__tabEnabled = true;
		__syncFlightFocusable();
		__currentState = __upState;
		__syncCursor();

		if (__constructor != null)
		{
			var method = __constructor;
			__constructor = null;

			method(this);
		}
	}

	@:noCompletion private override function __getBounds(rect:Rectangle, matrix:Matrix):Void
	{
		super.__getBounds(rect, matrix);
		if (__currentState == null || !__currentState.__hasBoundsContent()) return;

		var childMatrix = __currentState.__transform.clone();
		childMatrix.concat(matrix);
		var childRect = new Rectangle();
		__currentState.__getBounds(childRect, childMatrix);
		if (rect.isEmpty()) rect.copyFrom(childRect); else rect.copyFrom(rect.union(childRect));
	}

	@:noCompletion private override function __hasBoundsContent():Bool
	{
		return super.__hasBoundsContent() || (__currentState != null && __currentState.__hasBoundsContent());
	}

	@:noCompletion private override function __hasFlightBoundsContent():Bool
	{
		return super.__hasFlightBoundsContent() || (__currentState != null && __currentState.__hasFlightBoundsContent());
	}

	@:noCompletion private override function __hitTest(x:Float, y:Float, shapeFlag:Bool):Bool
	{
		return __hitTestState != null && __hitTestInteractive(x, y, shapeFlag);
	}

	@:noCompletion private function __hitTestInteractive(x:Float, y:Float, shapeFlag:Bool):Bool
	{
		if (!visible || __isMask || !mouseEnabled) return false;
		if (mask != null && !mask.__hitTestMask(x, y)) return false;
		var state = __hitTestState == null ? __currentState : __hitTestState;
		if (state == null) return false;
		#if openfl_flight_native_host
		final parentNode = flight.Node.getNodeParent(state.__flightNode);
		if (flight.FlightNode.same(parentNode, __flightNode))
		{
			flight.FlightNode.freeNullable(parentNode);
			return state.__hitTest(x, y, shapeFlag);
		}
		var local = globalToLocal(new Point(x, y));
		if (parentNode != null)
		{
			local = FlightDesktopDisplayNodes.getWorldTransform(parentNode).transformPoint(local);
			parentNode.free();
		}
		return state.__hitTest(local.x, local.y, shapeFlag);
		#else
		var stateParent = FlightNode.getNodeParent(cast state.__flightNode);
		if (cast stateParent == __flightNode) return state.__hitTest(x, y, shapeFlag);

		// Hit states have button-local transforms even if their nodes belong to
		// another display list. Test in the coordinate space the state uses.
		var point = new Point(x, y);
		var local = globalToLocal(point);
		if (stateParent != null)
		{
			FlightNode.convertNodeVector2LocalToGlobal(cast point, cast stateParent, cast local);
			local = point;
		}
		return state.__hitTest(local.x, local.y, shapeFlag);
		#end
	}

	@:noCompletion private override function __setStageReference(stage:Stage):Void
	{
		super.__setStageReference(stage);

		if (__currentState != null)
		{
			__currentState.__setStageReference(stage);
		}

		if (hitTestState != null && hitTestState != __currentState)
		{
			hitTestState.__setStageReference(stage);
		}
	}

	@:noCompletion private override function __setTransformDirty():Void
	{
		super.__setTransformDirty();

		if (__currentState != null)
		{
			__currentState.__setTransformDirty();
		}

		if (hitTestState != null && hitTestState != __currentState)
		{
			hitTestState.__setTransformDirty();
		}
	}

	// Getters & Setters
	#if openfljs
	private function get_enabled():Bool return __enabled;
	private function get_useHandCursor():Bool return __useHandCursor;
	#end

	private function set_enabled(value:Bool):Bool
	{
		#if openfljs
		__enabled = value;
		#else
		enabled = value;
		#end
		__syncCursor();
		return value;
	}

	private function set_useHandCursor(value:Bool):Bool
	{
		#if openfljs
		__useHandCursor = value;
		#else
		useHandCursor = value;
		#end
		__syncCursor();
		return value;
	}

	@:noCompletion private function get_downState():DisplayObject
	{
		return __downState;
	}

	@:noCompletion private function set_downState(downState:DisplayObject):DisplayObject
	{
		if (__downState != null && __currentState == __downState)
		{
			__currentState = downState;
		}

		return __downState = downState;
	}

	@:noCompletion private function get_hitTestState():DisplayObject
	{
		return __hitTestState;
	}

	@:noCompletion private function set_hitTestState(hitTestState:DisplayObject):DisplayObject
	{
		if (__hitTestState == hitTestState) return hitTestState;
		var previous = __hitTestState;
		__hitTestState = hitTestState;
		#if !openfl_flight_native_host
		FlightInteraction.setNodeHitArea(cast __flightNode, hitTestState == null ? null : cast hitTestState.__flightNode);
		#end
		if (stage != null)
		{
			if (previous != null && previous != __currentState) previous.__setStageReference(null);
			if (hitTestState != null && hitTestState != __currentState) hitTestState.__setStageReference(stage);
		}
		__setRenderDirty();
		return hitTestState;
	}

	@:noCompletion private function get_overState():DisplayObject
	{
		return __overState;
	}

	@:noCompletion private function set_overState(overState:DisplayObject):DisplayObject
	{
		if (__overState != null && __currentState == __overState)
		{
			__currentState = overState;
		}

		return __overState = overState;
	}

	@:noCompletion private function get_soundTransform():SoundTransform
	{
		if (__soundTransform == null)
		{
			__soundTransform = new SoundTransform();
		}

		return new SoundTransform(__soundTransform.volume, __soundTransform.pan);
	}

	@:noCompletion private function set_soundTransform(value:SoundTransform):SoundTransform
	{
		__soundTransform = new SoundTransform(value.volume, value.pan);
		return value;
	}

	@:noCompletion private function get_upState():DisplayObject
	{
		return __upState;
	}

	@:noCompletion private function set_upState(upState:DisplayObject):DisplayObject
	{
		if (__upState != null && __currentState == __upState)
		{
			__currentState = upState;
		}

		return __upState = upState;
	}

	@:noCompletion private function set___currentState(value:DisplayObject):DisplayObject
	{
		if (value == __currentState) return value;
		var previous = __currentState;

		if (value != null && value.parent != null)
		{
			value.parent.removeChild(value);
		}

		#if openfl_flight_native_host
		if (previous != null)
		{
			final previousParent = flight.Node.getNodeParent(previous.__flightNode);
			if (flight.FlightNode.same(previousParent, __flightNode)) FlightDesktopDisplayNodes.removeNodeChild(__flightNode, previous.__flightNode);
			flight.FlightNode.freeNullable(previousParent);
		}
		#else
		if (previous != null && cast FlightNode.getNodeParent(cast previous.__flightNode) == __flightNode)
		{
			FlightNode.removeNodeChild(cast __flightNode, cast previous.__flightNode);
		}
		#end
		if (stage != null && previous != null && previous != __hitTestState)
		{
			previous.__setStageReference(null);
		}

		__currentState = value;
		if (value != null)
		{
			#if openfl_flight_native_host
			final parent = flight.Node.getNodeParent(value.__flightNode);
			if (parent != null && !flight.FlightNode.same(parent, __flightNode)) FlightDesktopDisplayNodes.removeNodeChild(parent, value.__flightNode);
			flight.FlightNode.freeNullable(parent);
			FlightDesktopDisplayNodes.addNodeChildAt(__flightNode, value.__flightNode, 0);
			#else
			var flightParent = FlightNode.getNodeParent(cast value.__flightNode);
			if (flightParent != null && cast flightParent != __flightNode)
			{
				FlightNode.removeNodeChild(cast flightParent, cast value.__flightNode);
			}
			FlightNode.addNodeChildAt(cast __flightNode, cast value.__flightNode, 0);
			#end
			if (stage != null) value.__setStageReference(stage);
		}
		__setRenderDirty();

		return value;
	}

	@:noCompletion private function __syncCursor():Void
	{
		#if !openfl_flight_native_host
		FlightInteraction.setNodeCursor(cast __flightNode, useHandCursor && !__ignoreEvent && enabled ? "pointer" : null);
		#end
		if (stage != null) stage.__refreshMouseCursor();
	}

	@:noCompletion private override function __getCursor():MouseCursor
	{
		return (useHandCursor && !__ignoreEvent && enabled) ? BUTTON : null;
	}

	#if !openfl_flight_native_host
	@:noCompletion private function __dispatchFlightMouse(type:String, data:FlightPointerEventData):Void
	{
		dispatchEvent(new MouseEvent(type, true, false, data.localX, data.localY, null, data.ctrlKey, data.altKey, data.shiftKey, data.buttons != 0));
	}

	@:noCompletion private function __flight_onPointerDown(data:FlightPointerEventData):Void __dispatchFlightMouse(MouseEvent.MOUSE_DOWN, data);

	@:noCompletion private function __flight_onPointerOut(data:FlightPointerEventData):Void __dispatchFlightMouse(MouseEvent.MOUSE_OUT, data);

	@:noCompletion private function __flight_onPointerOver(data:FlightPointerEventData):Void __dispatchFlightMouse(MouseEvent.MOUSE_OVER, data);

	@:noCompletion private function __flight_onPointerUp(data:FlightPointerEventData):Void __dispatchFlightMouse(MouseEvent.MOUSE_UP, data);
	#end

	// Event Handlers
	@:noCompletion private function __this_onMouseDown(event:MouseEvent):Void
	{
		__syncCursor();
		if (enabled)
		{
			__currentState = downState;
		}
	}

	@:noCompletion private function __this_onMouseOut(event:MouseEvent):Void
	{
		__ignoreEvent = false;
		__syncCursor();

		if (upState != __currentState)
		{
			__currentState = upState;
		}
	}

	@:noCompletion private function __this_onMouseOver(event:MouseEvent):Void
	{
		if (event.buttonDown && stage != null && stage.__tracksMenuRelease(this))
		{
			__ignoreEvent = false;
			__currentState = downState;
			__syncCursor();
			return;
		}
		if (event.buttonDown)
		{
			__ignoreEvent = true;
		}
		__syncCursor();

		if (overState != __currentState && overState != null && !__ignoreEvent && enabled)
		{
			__currentState = overState;
		}
	}

	@:noCompletion private function __this_onMouseUp(event:MouseEvent):Void
	{
		__ignoreEvent = false;
		__syncCursor();

		if (enabled && overState != null)
		{
			__currentState = overState;
		}
		else
		{
			__currentState = upState;
		}
	}
}
#else
typedef SimpleButton = flash.display.SimpleButton;
typedef SimpleButton2 = flash.display.SimpleButton.SimpleButton2;
#end
