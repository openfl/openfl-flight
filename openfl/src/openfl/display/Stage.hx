package openfl.display;

#if !flash
#if openfl_flight_web
import flight.esm.Scene2D as FlightScene2D;
import flight.esm.Signals as FlightSignals;
import flight.esm.types.scene2d_contract.Types.Scene2D as FlightScene;
#elseif openfl_flight_native_host
import openfl.display._internal.FlightDesktopScene as FlightScene;
#else
import flight.Scene2D as FlightScene2D;
import flight.Signals as FlightSignals;
import flight.types.Scene2D as FlightScene;
#end
import haxe.ds.ArraySort;
import openfl.display3D.Context3D;
import openfl.errors.IllegalOperationError;
import openfl.events.Event;
import openfl.events.EventPhase;
import openfl.events.FocusEvent;
import openfl.events.FullScreenEvent;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
import openfl.events.StageOrientationEvent;
import openfl.events.TouchEvent;
import openfl.events.UncaughtErrorEvent;
import openfl.events.UncaughtErrorEvents;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.geom.Transform;
#if ((cpp || neko) && hxtelemetry && !macro)
import openfl.profiler.Telemetry;
import openfl.profiler.Telemetry.TelemetryCommandName;
#end
#if (!openfl_flight_web && !openfl_flight_native_host)
import openfl.text.TextField;
#end
import openfl.ui.Keyboard;
import openfl.ui.KeyLocation;
import openfl.ui.Mouse;
import openfl.ui.MouseCursor;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;
import openfl.Vector;
#if !flash
import lime.app.IModule;
#end
#if ((!lime_flight && lime) && !openfl_flight_native_host)
import lime.app.Application;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import lime.ui.MouseWheelMode;
import lime.ui.Window;
#end
#if (js && html5)
import js.html.Element;
#elseif js
private typedef Element = Dynamic;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
@:access(openfl.display.InteractiveObject)
@:access(openfl.display.LoaderInfo)
@:access(openfl.events.Event)
@:access(openfl.events.EventDispatcher)
@:access(openfl.events.KeyboardEvent)
@:access(openfl.events.MouseEvent)
@:access(openfl.events.TouchEvent)
@:access(openfl.events.UncaughtErrorEvents)
@:access(openfl.ui.Keyboard)
@:access(openfl.ui.Mouse)
class Stage extends DisplayObjectContainer #if !flash implements IModule #end
{
	/**
		Whether the application supports changes in the stage orientation (and
		device rotation).

		@see `Stage.orientation`
		@see `Stage.deviceOrientation`
		@see `Stage.autoOrients`
		@see `Stage.setOrientation`
		@see `Stage.supportedOrientations`
	**/
	public static var supportsOrientationChange(get, never):Bool;
	/**
		Specifies whether the stage automatically changes orientation when the
		device orientation changes.

		The initial value of this property is derived from the `autoOrients`
		element of the application descriptor and defaults to `false`. When
		changing the property to `false`, the behavior is not guaranteed. On
		some devices, the stage remains in the current orientation. On others,
		the stage orientation changes to a device-defined "standard"
		orientation, after which, no further stage orientation changes occur.

		_OpenFL target support:_ May be set when targeting Adobe AIR only.
		Always returns `false` on all other targets. Orientation may be
		restricted at build-time only in a project.xml file using
		`<app orientation="landscape"/>` or `<app orientation="portrait"/>`.

		_Adobe AIR profile support:_ This feature is supported on mobile
		devices, but it is not supported on desktop operating systems or AIR for
		TV devices. You can test for support at run time using the
		`Stage.supportsOrientationChange` property. See
		[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
		for more information regarding API support across multiple profiles.

		@see `Stage.supportsOrientationChange`
		@see `Stage.orientation`
	**/
	public var autoOrients(get, set):Bool;
	/**
		A value from the StageAlign class that specifies the alignment of the
		stage in Flash Player or the browser. The following are valid values:

		The `align` property is only available to an object that is
		in the same security sandbox as the Stage owner (the main SWF file). To
		avoid this, the Stage owner can grant permission to the domain of the
		calling object by calling the `Security.allowDomain()` method
		or the `Security.alowInsecureDomain()` method. For more
		information, see the "Security" chapter in the _OpenFL
		Developer's Guide_.
	**/
	public var align:StageAlign;
	/**
		Specifies whether this stage allows the use of the full screen mode
	**/
	public var allowsFullScreen(default, null):Bool;
	/**
		Specifies whether this stage allows the use of the full screen with text input mode
	**/
	public var allowsFullScreenInteractive(default, null):Bool;
	/**
		The associated Lime Application instance.
	**/
	public var application(default, null):Application;
	/** The browser page zoom relative to the scale at which this Stage opened. **/
	public var browserZoomFactor(get, never):Float;
	/**
		The window background color.
	**/
	public var color(get, set):Null<Int>;
	/**
		Specifies the effective pixel scaling factor of the stage. This
		value is 1 on standard screens and HiDPI (Retina display)
		screens. When the stage is rendered on HiDPI screens the pixel
		resolution is doubled; even if the stage scaling mode is set to
		`StageScaleMode.NO_SCALE`. `Stage.stageWidth` and `Stage.stageHeight`
		continue to be reported in classic pixel units.
	**/
	public var contentsScaleFactor(get, never):Float;
	/**
		**BETA**

		The current Context3D the default display renderer.

		This property is supported only when using hardware rendering.
	**/
	public var context3D(default, null):Context3D;
	/**
		The physical orientation of the device.

		On devices with slide-out keyboards, the state of the keyboard has a
		higher priority in determining the device orientation than the rotation
		detected by the accelerometer. Thus on a portrait-aspect device with a
		side-mounted keyboard, the `deviceOrientation` property will report
		`ROTATED_LEFT` when the keyboard is open no matter how the user is
		holding the device.

		Use the constants defined in the StageOrientation class when setting or
		comparing values for this property.

		_OpenFL target support:_ This feature is supported on iOS and Android
		mobile devices, but it is not supported on desktop operating systems.
		You can test for support at run time using the
		`Stage.supportsOrientationChange` property.

		_AIR profile support:_ This feature is supported on mobile devices, but
		it is not supported on desktop operating systems or AIR for TV devices.
		You can test for support at run time using the
		`Stage.supportsOrientationChange` property. See
		[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
		for more information regarding API support across multiple profiles.
	**/
	public var deviceOrientation(get, never):StageOrientation;
	/**
		A value from the StageDisplayState class that specifies which display
		state to use. The following are valid values:

		* `StageDisplayState.FULL_SCREEN` Sets the OpenFL application to expand
		the stage over the user's entire screen, with keyboard input disabled.
		* `StageDisplayState.FULL_SCREEN_INTERACTIVE` Sets the OpenFL
		application to expand the stage over the user's entire screen, with
		keyboard input allowed. (Not available for content running in Adobe
		Flash Player.)
		* `StageDisplayState.NORMAL` Sets the OpenFL application back to
		the standard stage display mode.


		The scaling behavior of the movie in full-screen mode is determined by
		the `scaleMode` setting (set using the
		`Stage.scaleMode` property or the SWF file's `embed`
		tag settings in the HTML file). If the `scaleMode` property is
		set to `noScale` while the application transitions to
		full-screen mode, the Stage `width` and `height`
		properties are updated, and the Stage dispatches a `resize`
		event. If any other scale mode is set, the stage and its contents are
		scaled to fill the new screen dimensions. The Stage object retains its
		original `width` and `height` values and does not
		dispatch a `resize` event.

		The following restrictions apply to SWF files that play within an HTML
		page (not those using the stand-alone Flash Player or not running in the
		AIR runtime):


		* To enable full-screen mode, add the `allowFullScreen`
		parameter to the `object` and `embed` tags in the
		HTML page that includes the SWF file, with `allowFullScreen`
		set to `"true"`, as shown in the following example:
		* Full-screen mode is initiated in response to a mouse click or key
		press by the user; the movie cannot change `Stage.displayState`
		without user input. Flash runtimes restrict keyboard input in full-screen
		mode. Acceptable keys include keyboard shortcuts that terminate
		full-screen mode and non-printing keys such as arrows, space, Shift, and
		Tab keys. Keyboard shortcuts that terminate full-screen mode are: Escape
		(Windows, Linux, and Mac), Control+W(Windows), Command+W(Mac), and
		Alt+F4.

		A Flash runtime dialog box appears over the movie when users enter
		full-screen mode to inform the users they are in full-screen mode and that
		they can press the Escape key to end full-screen mode.

		* Starting with Flash Player 9.0.115.0, full-screen works the same in
		windowless mode as it does in window mode. If you set the Window Mode
		(`wmode` in the HTML) to Opaque Windowless
		(`opaque`) or Transparent Windowless
		(`transparent`), full-screen can be initiated, but the
		full-screen window will always be opaque.

		These restrictions are _not_ present for SWF content running in
		the stand-alone Flash Player or in AIR. AIR supports an interactive
		full-screen mode which allows keyboard input.

		For AIR content running in full-screen mode, the system screen saver
		and power saving options are disabled while video content is playing and
		until either the video stops or full-screen mode is exited.

		On Linux, setting `displayState` to
		`StageDisplayState.FULL_SCREEN` or
		`StageDisplayState.FULL_SCREEN_INTERACTIVE` is an asynchronous
		operation.

		@throws SecurityError Calling the `displayState` property of a
							  Stage object throws an exception for any caller that
							  is not in the same security sandbox as the Stage
							  owner (the main SWF file). To avoid this, the Stage
							  owner can grant permission to the domain of the
							  caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
							  Trying to set the `displayState` property
							  while the settings dialog is displayed, without a
							  user response, or if the `param` or
							  `embed` HTML tag's
							  `allowFullScreen` attribute is not set to
							  `true` throws a security error.
	**/
	public var displayState(get, set):StageDisplayState;
	#if (commonjs || (openfljs && openfl_flight_web))
	/**
		The parent HTML element where this Stage is embedded.
	**/
	public var element:Element;
	#end
	/**
		The interactive object with keyboard focus; or `null` if focus
		is not set or if the focused object belongs to a security sandbox to which
		the calling object does not have access.

		@throws Error Throws an error if focus cannot be set to the target.
	**/
	public var focus(get, set):InteractiveObject;
	/**
		Gets and sets the frame rate of the stage. The frame rate is defined as
		frames per second. By default the rate is set to the frame rate of the
		first SWF file loaded. Valid range for the frame rate is from 0.01 to 1000
		frames per second.

		**Note:** An application might not be able to follow high frame rate
		settings, either because the target platform is not fast enough or the
		player is synchronized to the vertical blank timing of the display device
		(usually 60 Hz on LCD devices). In some cases, a target platform might
		also choose to lower the maximum frame rate if it anticipates high CPU
		usage.

		For content running in Adobe AIR, setting the `frameRate`
		property of one Stage object changes the frame rate for all Stage objects
		(used by different NativeWindow objects).

		@throws SecurityError Calling the `frameRate` property of a
							  Stage object throws an exception for any caller that
							  is not in the same security sandbox as the Stage
							  owner (the main SWF file). To avoid this, the Stage
							  owner can grant permission to the domain of the
							  caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var frameRate(get, set):Float;
	/**
		Returns the height of the monitor that will be used when going to full
		screen size, if that state is entered immediately. If the user has
		multiple monitors, the monitor that's used is the monitor that most of
		the stage is on at the time.
		**Note**: If the user has the opportunity to move the browser from one
		monitor to another between retrieving the value and going to full
		screen size, the value could be incorrect. If you retrieve the value
		in an event handler that sets `Stage.displayState` to
		`StageDisplayState.FULL_SCREEN`, the value will be correct.

		This is the pixel height of the monitor and is the same as the stage
		height would be if `Stage.align` is set to `StageAlign.TOP_LEFT` and
		`Stage.scaleMode` is set to `StageScaleMode.NO_SCALE`.
	**/
	public var fullScreenHeight(get, never):UInt;
	/**
		Sets OpenFL to scale a specific region of the stage to
		full-screen mode. If available, the OpenFL scales in hardware,
		which uses the graphics and video card on a user's computer, and
		generally displays content more quickly than software scaling.
		When this property is set to a valid rectangle and the `displayState`
		property is set to full-screen mode, OpenFL scales the
		specified area. The actual Stage size in pixels within Haxe
		does not change. OpenFL enforces a minimum limit for the
		size of the rectangle to accommodate the standard "Press Esc to exit
		full-screen mode" message. This limit is usually around 260 by 30
		pixels but can vary on platform and OpenFL version.

		This property can only be set when the OpenFL is not in
		full-screen mode. To use this property correctly, set this property
		first, then set the `displayState` property to full-screen mode, as
		shown in the code examples.

		To enable scaling, set the `fullScreenSourceRect` property to a
		rectangle object:

		```haxe
		// valid, will enable hardware scaling
		stage.fullScreenSourceRect = new Rectangle(0,0,320,240);
		```

		To disable scaling, set `fullScreenSourceRect=null`.

		```haxe
		stage.fullScreenSourceRect = null;
		```

		The end user also can select within Flash Player Display Settings to
		turn off hardware scaling, which is enabled by default. For more
		information, see <a href="http://www.adobe.com/go/display_settings"
		scope="external">www.adobe.com/go/display_settings</a>.
	**/
	public var fullScreenSourceRect(get, set):Rectangle;
	/**
		Returns the width of the monitor that will be used when going to full
		screen size, if that state is entered immediately. If the user has
		multiple monitors, the monitor that's used is the monitor that most of
		the stage is on at the time.
		**Note**: If the user has the opportunity to move the browser from one
		monitor to another between retrieving the value and going to full
		screen size, the value could be incorrect. If you retrieve the value
		in an event handler that sets `Stage.displayState` to
		`StageDisplayState.FULL_SCREEN`, the value will be correct.

		This is the pixel width of the monitor and is the same as the stage
		width would be if `Stage.align` is set to `StageAlign.TOP_LEFT` and
		`Stage.scaleMode` is set to `StageScaleMode.NO_SCALE`.
	**/
	public var fullScreenWidth(get, never):UInt;
	/**
		The current orientation of the stage. This property is set to one of
		four values, defined as constants in the StageOrientation class:

		| StageOrientation constant        | Stage orientation                                         |
		| -------------------------------- | --------------------------------------------------------- |
		| `StageOrientation.DEFAULT`       | The screen is in the default orientation (right-side up). |
		| `StageOrientation.ROTATED_RIGHT` | The screen is rotated right.                              |
		| `StageOrientation.ROTATED_LEFT`  | The screen is rotated left.                               |
		| `StageOrientation.UPSIDE_DOWN`   | The screen is rotated upside down.                        |
		| `StageOrientation.UNKNOWN`       | The application has not yet determined the initial orientation of the screen. You can add an event listener for the `orientationChange` event |

		To set the stage orientation, use the `setOrientation()` method.
	**/
	public var orientation(get, never):StageOrientation;
	/**
		A value from the StageQuality class that specifies which rendering quality
		is used. The following are valid values:

		* `StageQuality.LOW` - Low rendering quality. Graphics are
		not anti-aliased, and bitmaps are not smoothed, but runtimes still use
		mip-mapping.
		* `StageQuality.MEDIUM` - Medium rendering quality.
		Graphics are anti-aliased using a 2 x 2 pixel grid, bitmap smoothing is
		dependent on the `Bitmap.smoothing` setting. Runtimes use
		mip-mapping. This setting is suitable for movies that do not contain
		text.
		* `StageQuality.HIGH` - High rendering quality. Graphics
		are anti-aliased using a 4 x 4 pixel grid, and bitmap smoothing is
		dependent on the `Bitmap.smoothing` setting. Runtimes use
		mip-mapping. This is the default rendering quality setting that Flash
		Player uses.
		* `StageQuality.BEST` - Very high rendering quality.
		Graphics are anti-aliased using a 4 x 4 pixel grid. If
		`Bitmap.smoothing` is `true` the runtime uses a high
		quality downscale algorithm that produces fewer artifacts (however, using
		`StageQuality.BEST` with `Bitmap.smoothing` set to
		`true` slows performance significantly and is not a recommended
		setting).


		Higher quality settings produce better rendering of scaled bitmaps.
		However, higher quality settings are computationally more expensive. In
		particular, when rendering scaled video, using higher quality settings can
		reduce the frame rate.

		In the desktop profile of Adobe AIR, `quality` can be set to
		`StageQuality.BEST` or `StageQuality.HIGH`(and the
		default value is `StageQuality.HIGH`). Attempting to set it to
		another value has no effect (and the property remains unchanged). In the
		moble profile of AIR, all four quality settings are available. The default
		value on mobile devices is `StageQuality.MEDIUM`.

		For content running in Adobe AIR, setting the `quality`
		property of one Stage object changes the rendering quality for all Stage
		objects (used by different NativeWindow objects).
		**_Note:_** The operating system draws the device fonts, which are
		therefore unaffected by the `quality` property.

		@throws SecurityError Calling the `quality` property of a Stage
							  object throws an exception for any caller that is
							  not in the same security sandbox as the Stage owner
							 (the main SWF file). To avoid this, the Stage owner
							  can grant permission to the domain of the caller by
							  calling the `Security.allowDomain()`
							  method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var quality(get, set):StageQuality;
	/**
		A value from the StageScaleMode class that specifies which scale mode to
		use. The following are valid values:

		* `StageScaleMode.EXACT_FIT` - The entire application is
		visible in the specified area without trying to preserve the original
		aspect ratio. Distortion can occur, and the application may appear
		stretched or compressed.
		* `StageScaleMode.SHOW_ALL` - The entire application is
		visible in the specified area without distortion while maintaining the
		original aspect ratio of the application. Borders can appear on two sides
		of the application.
		* `StageScaleMode.NO_BORDER` - The entire application fills
		the specified area, without distortion but possibly with some cropping,
		while maintaining the original aspect ratio of the application.
		* `StageScaleMode.NO_SCALE` - The entire application is
		fixed, so that it remains unchanged even as the size of the player window
		changes. Cropping might occur if the player window is smaller than the
		content.


		@throws SecurityError Calling the `scaleMode` property of a
							  Stage object throws an exception for any caller that
							  is not in the same security sandbox as the Stage
							  owner (the main SWF file). To avoid this, the Stage
							  owner can grant permission to the domain of the
							  caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var scaleMode(get, set):StageScaleMode;
	/**
		Specifies whether to show or hide the default items in the Flash
		runtime context menu.
		If the `showDefaultContextMenu` property is set to `true` (the
		default), all context menu items appear. If the
		`showDefaultContextMenu` property is set to `false`, only the Settings
		and About... menu items appear.

		@throws SecurityError Calling the `showDefaultContextMenu` property of
							  a Stage object throws an exception for any
							  caller that is not in the same security sandbox
							  as the Stage owner (the main SWF file). To avoid
							  this, the Stage owner can grant permission to
							  the domain of the caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method. For
							  more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var showDefaultContextMenu:Bool;
	/**
		The area of the stage that is currently covered by the software
		keyboard.
		The area has a size of zero (0,0,0,0) when the soft keyboard is not
		visible.

		When the keyboard opens, the `softKeyboardRect` is set at the time the
		softKeyboardActivate event is dispatched. If the keyboard changes size
		while open, the runtime updates the `softKeyboardRect` property and
		dispatches an additional softKeyboardActivate event.

		**Note:** On Android, the area covered by the keyboard is estimated
		when the operating system does not provide the information necessary
		to determine the exact area. This problem occurs in fullscreen mode
		and also when the keyboard opens in response to an InteractiveObject
		receiving focus or invoking the `requestSoftKeyboard()` method.
	**/
	public var softKeyboardRect:Rectangle;
	/**
		A list of Stage3D objects available for displaying 3-dimensional content.

		You can use only a limited number of Stage3D objects at a time. The number of
		available Stage3D objects depends on the platform and on the available hardware.

		A Stage3D object draws in front of a StageVideo object and behind the OpenFL
		display list.
	**/
	public var stage3Ds(default, null):Vector<Stage3D>;
	/**
		Specifies whether or not objects display a glowing border when they have
		focus.

		@throws SecurityError Calling the `stageFocusRect` property of
							  a Stage object throws an exception for any caller
							  that is not in the same security sandbox as the
							  Stage owner (the main SWF file). To avoid this, the
							  Stage owner can grant permission to the domain of
							  the caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var stageFocusRect:Bool;
	/**
		The current height, in pixels, of the Stage.

		If the value of the `Stage.scaleMode` property is set to
		`StageScaleMode.NO_SCALE` when the user resizes the window, the
		Stage content maintains its size while the `stageHeight`
		property changes to reflect the new height size of the screen area
		occupied by the SWF file.(In the other scale modes, the
		`stageHeight` property always reflects the original height of
		the SWF file.) You can add an event listener for the `resize`
		event and then use the `stageHeight` property of the Stage
		class to determine the actual pixel dimension of the resized Flash runtime
		window. The event listener allows you to control how the screen content
		adjusts when the user resizes the window.

		Air for TV devices have slightly different behavior than desktop
		devices when you set the `stageHeight` property. If the
		`Stage.scaleMode` property is set to
		`StageScaleMode.NO_SCALE` and you set the
		`stageHeight` property, the stage height does not change until
		the next frame of the SWF.

		**Note:** In an HTML page hosting the SWF file, both the
		`object` and `embed` tags' `height`
		attributes must be set to a percentage (such as `100%`), not
		pixels. If the settings are generated by JavaScript code, the
		`height` parameter of the `AC_FL_RunContent() `
		method must be set to a percentage, too. This percentage is applied to the
		`stageHeight` value.

		@throws SecurityError Calling the `stageHeight` property of a
							  Stage object throws an exception for any caller that
							  is not in the same security sandbox as the Stage
							  owner (the main SWF file). To avoid this, the Stage
							  owner can grant permission to the domain of the
							  caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var stageHeight(default, null):Int;
	/**
		Specifies the current width, in pixels, of the Stage.

		If the value of the `Stage.scaleMode` property is set to
		`StageScaleMode.NO_SCALE` when the user resizes the window, the
		Stage content maintains its defined size while the `stageWidth`
		property changes to reflect the new width size of the screen area occupied
		by the SWF file.(In the other scale modes, the `stageWidth`
		property always reflects the original width of the SWF file.) You can add
		an event listener for the `resize` event and then use the
		`stageWidth` property of the Stage class to determine the
		actual pixel dimension of the resized Flash runtime window. The event
		listener allows you to control how the screen content adjusts when the
		user resizes the window.

		Air for TV devices have slightly different behavior than desktop
		devices when you set the `stageWidth` property. If the
		`Stage.scaleMode` property is set to
		`StageScaleMode.NO_SCALE` and you set the
		`stageWidth` property, the stage width does not change until
		the next frame of the SWF.

		**Note:** In an HTML page hosting the SWF file, both the
		`object` and `embed` tags' `width`
		attributes must be set to a percentage (such as `100%`), not
		pixels. If the settings are generated by JavaScript code, the
		`width` parameter of the `AC_FL_RunContent() `
		method must be set to a percentage, too. This percentage is applied to the
		`stageWidth` value.

		@throws SecurityError Calling the `stageWidth` property of a
							  Stage object throws an exception for any caller that
							  is not in the same security sandbox as the Stage
							  owner (the main SWF file). To avoid this, the Stage
							  owner can grant permission to the domain of the
							  caller by calling the
							  `Security.allowDomain()` method or the
							  `Security.allowInsecureDomain()` method.
							  For more information, see the "Security" chapter in
							  the _OpenFL Developer's Guide_.
	**/
	public var stageWidth(default, null):Int;
	/**
		The orientations supported by the current device.

		You can use the orientation strings included in this list as parameters
		for the `setOrientation()` method. Setting an unsupported orientation
		fails without error.

		The possible orientations include:

		| StageOrientation constant        | Stage orientation                                         |
		| -------------------------------- | --------------------------------------------------------- |
		| `StageOrientation.DEFAULT`       | The screen is in the default orientation (right-side up). |
		| `StageOrientation.ROTATED_RIGHT` | The screen is rotated right.                              |
		| `StageOrientation.ROTATED_LEFT`  | The screen is rotated left.                               |
		| `StageOrientation.UPSIDE_DOWN`   | The screen is rotated upside down.                        |

		_OpenFL target support:_ Returns orientation values when targeting Adobe
		AIR only. On all other targets, returns an empty vector.

		_Adobe AIR profile support:_ This feature is supported on mobile
		devices, but it is not supported on desktop operating systems or AIR for
		TV devices. You can test for support at run time using the
		`Stage.supportsOrientationChange` property. See
		[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
		for more information regarding API support across multiple profiles.

		@see `Stage.setOrientation()`
		@see `Stage.orientation`
	**/
	public var supportedOrientations(get, never):Vector<StageOrientation>;
	/**
		The associated Lime Window instance for this Stage.
	**/
	public var window(default, null):Window;
	#if (sys && (!flash_doc_gen || air_doc_gen))
	/**

	**/
	public var nativeWindow(default, null):openfl.display.NativeWindow;
	#end

	@:noCompletion private var __autoOrients:Bool;
	private var __browserZoomFactor:Float = 1.0;
	#if openfl_flight_web
	private var __browserZoomAffectsBackingScale:Bool = false;
	#end
	@:noCompletion private var __color:Null<Int>;
	@:noCompletion private var __contentsScaleFactor:Float;
	@:noCompletion private var __currentTabOrderIndex:Int;
	@:noCompletion private var __displayState:StageDisplayState;
	@:noCompletion private var __displayMatrix:Matrix;
	@:noCompletion private var __deltaTime:Int;
	@:noCompletion private var __dragBounds:Rectangle;
	@:noCompletion private var __dragObject:Sprite;
	@:noCompletion private var __dragOffsetX:Float;
	@:noCompletion private var __dragOffsetY:Float;
	@:noCompletion private var __focus:InteractiveObject;
	@:noCompletion private var __cacheFocus:InteractiveObject;
	@:noCompletion private var __cancelKeySignal:Bool;
	@:noCompletion private var __frameRate:Float;
	@:noCompletion private var __fullScreenSourceRect:Rectangle;
	@:noCompletion private var __invalidated:Bool;
	@:noCompletion private var __logicalHeight:Int;
	@:noCompletion private var __logicalWidth:Int;
	@:noCompletion private var __macKeyboard:Bool;
	@:noCompletion private var __mouseClickCount:Int;
	private var __lastClickTarget:InteractiveObject;
	private var __lastClickTime:Int;
	@:noCompletion private var __mouseDownLeft:InteractiveObject;
	@:noCompletion private var __mouseDownMiddle:InteractiveObject;
	@:noCompletion private var __mouseDownRight:InteractiveObject;
	@:noCompletion private var __mouseOutStack:Array<DisplayObject>;
	@:noCompletion private var __mouseOverTarget:InteractiveObject;
	@:noCompletion private var __mouseX:Float;
	@:noCompletion private var __mouseY:Float;
	@:noCompletion private var __pendingMouseEvent:Bool;
	private var __pendingMouseFromTouch:Bool;
	@:noCompletion private var __pendingMouseX:Float;
	@:noCompletion private var __pendingMouseY:Float;
	@:noCompletion private var __primaryMouseButtonDown:Bool;
	#if (openfl_flight_web || openfl_flight_native_host)
	private var __mouseTouch:StageTouchContact;
	private final __directTouches:Map<Int, StageTouchContact> = [];
	#end
	#if openfl_flight_native_host
	private var __primaryDirectTouch:Null<Int>;
	#end
	@:noCompletion private var __orientation:StageOrientation;
	@:noCompletion private var __quality:StageQuality;
	@:noCompletion private var __scaleMode:StageScaleMode;
	@:noCompletion private var __scene:FlightScene;
	@:noCompletion private var __rollOutStack:Array<DisplayObject>;
	@:noCompletion private var __untransformedMouseX:Float;
	@:noCompletion private var __untransformedMouseY:Float;

	public function new(
			#if (commonjs || (openfljs && openfl_flight_web))
			width:Dynamic = 0, height:Dynamic = 0, color:Null<Int> = null, documentClass:Class<Dynamic> = null, windowAttributes:Dynamic = null
			#else
			window:Window, color:Null<Int> = null
			#end)
	{
		#if ((cpp || neko) && hxtelemetry && !macro)
		Telemetry.__initialize();
		#end
		super();
		this.stage = this;
		this.name = null;
		__autoOrients = false;
		__color = 0xFFFFFFFF;
		__contentsScaleFactor = 1;
		__currentTabOrderIndex = 0;
		__displayState = StageDisplayState.NORMAL;
		__displayMatrix = new Matrix();
		__frameRate = 60;
		__mouseX = 0;
		__mouseY = 0;
		__primaryMouseButtonDown = false;
		__orientation = StageOrientation.UNKNOWN;
		__quality = StageQuality.HIGH;
		__scaleMode = StageScaleMode.NO_SCALE;
		__logicalWidth = 0;
		__logicalHeight = 0;
		__macKeyboard = #if mac true #else false #end;
		__mouseClickCount = 0;
		__mouseOutStack = [];
		__rollOutStack = [];
		__pendingMouseEvent = false;
		var root = openfl.Lib.current;
		if (root.__loaderInfo == null)
		{
			root.__loaderInfo = LoaderInfo.create(null);
			root.__loaderInfo.content = root;
		}
		__uncaughtErrorEvents = root.__loaderInfo.uncaughtErrorEvents;
		openfl.events.EventDispatcher.__findListenerErrorHandler = __findListenerErrorHandler;
		align = StageAlign.TOP_LEFT;
		allowsFullScreen = true;
		allowsFullScreenInteractive = true;
		showDefaultContextMenu = true;
		softKeyboardRect = new Rectangle();
		stageFocusRect = true;
		stage3Ds = new Vector<Stage3D>();
		for (i in 0...#if mobile 2 #else 4 #end) stage3Ds.push(new Stage3D(this));

		#if (commonjs || (openfljs && openfl_flight_web))
		var window:Window = (width is Window) ? cast width : null;
		if (window != null) color = cast height;
		#end
		this.window = window;
		if (window != null)
		{
			application = cast window.application;
			stageWidth = window.width;
			stageHeight = window.height;
			__contentsScaleFactor = window.scale;
		}
		else
		{
			#if (commonjs || (openfljs && openfl_flight_web))
			stageWidth = Std.int(width);
			stageHeight = Std.int(height);
			#else
			stageWidth = 0;
			stageHeight = 0;
			#end
		}

		#if openfl_flight_native_host
		__scene = new FlightScene(stageWidth, stageHeight);
		__flightNode = __scene.takeRoot();
		#else
		__scene = FlightScene2D.createScene2D();
		__flightNode = __scene.root;
		FlightScene2D.setScene2DSize(__scene, stageWidth, stageHeight);
		#end
		this.color = color;
		#if (openfl_flight_web && (commonjs || openfljs))
		if (window == null)
		{
			var attributes:Dynamic = windowAttributes == null ? {} : Reflect.copy(windowAttributes);
			element = Reflect.field(attributes, "element");
			if (element == null) element = js.Browser.document.createDivElement();
			Reflect.setField(attributes, "element", element);
			Reflect.setField(attributes, "stage", this);
			Reflect.setField(attributes, "width", stageWidth);
			Reflect.setField(attributes, "height", stageHeight);
			if (!Reflect.hasField(attributes, "resizable")) Reflect.setField(attributes, "resizable", stageWidth == 0 && stageHeight == 0);
			if (Reflect.field(attributes, "resizable") == true)
			{
				if (element.style.width == "") element.style.width = "100%";
				if (element.style.height == "") element.style.height = "100%";
			}
			application = new openfl.display.Application();
			window = application.createWindow(attributes);
			__contentsScaleFactor = window.scale;
		}
		#end

		__resize();
		if (openfl.Lib.current.stage == null)
		{
			addChild(openfl.Lib.current);
		}
		#if (!(!lime_flight && lime) && !openfl_flight_native_host)
		// lime's onFullscreen, like stock Lime's, fires only on entry; the host signal also reports the exit
		if (window != null && @:privateAccess window.host != null)
		{
			@:privateAccess window.host.fullscreenChanged.subscribe(_ -> __onFlightWindowFullscreen());
		}
		#end
		#if (openfl_flight_web && (commonjs || openfljs))
		if (documentClass != null)
		{
			var previousStage = DisplayObject.__initStageReference;
			DisplayObject.__initStageReference = this;
			var document:DisplayObject;
			try
			{
				document = cast Type.createInstance(documentClass, []);
			}
			catch (error:Dynamic)
			{
				DisplayObject.__initStageReference = previousStage;
				throw error;
			}
			DisplayObject.__initStageReference = previousStage;
			addChild(document);
			document.dispatchEvent(new Event(Event.ADDED_TO_STAGE));
		}
		#end
	}

	/**
		Calling the `invalidate()` method signals Flash runtimes to
		alert display objects on the next opportunity it has to render the display
		list (for example, when the playhead advances to a new frame). After you
		call the `invalidate()` method, when the display list is next
		rendered, the Flash runtime sends a `render` event to each
		display object that has registered to listen for the `render`
		event. You must call the `invalidate()` method each time you
		want the Flash runtime to send `render` events.

		The `render` event gives you an opportunity to make changes
		to the display list immediately before it is actually rendered. This lets
		you defer updates to the display list until the latest opportunity. This
		can increase performance by eliminating unnecessary screen updates.

		The `render` event is dispatched only to display objects
		that are in the same security domain as the code that calls the
		`stage.invalidate()` method, or to display objects from a
		security domain that has been granted permission via the
		`Security.allowDomain()` method.

	**/
	public override function invalidate():Void
	{
		__invalidated = true;
		__renderDirty = true;
	}

	public override function localToGlobal(pos:Point):Point return pos.clone();

	/**
		Sets the stage to the specified orientation.

		Set the `newOrientation` parameter to one of the following four values
		defined as constants in the StageOrientation class:

		| StageOrientation constant        | Stage orientation                                         |
		| -------------------------------- | --------------------------------------------------------- |
		| `StageOrientation.DEFAULT`       | The screen is in the default orientation (right-side up). |
		| `StageOrientation.ROTATED_RIGHT` | The screen is rotated right.                              |
		| `StageOrientation.ROTATED_LEFT`  | The screen is rotated left.                               |
		| `StageOrientation.UPSIDE_DOWN`   | The screen is rotated upside down.                        |

		Do not set the parameter to `StageOrientation.UNKNOWN` or any string
		value other than those listed in the table.

		Check the list provided by the `supportedOrientations` property to
		determine which orientations are supported by the current device.

		Setting the orientation is an asynchronous operation. It is not
		guaranteed to be complete immediately after you call the
		`setOrientation()` method. Add an event listener for the
		`orientationChange` event to determine when the orientation change is
		complete.

		**Note:** The `setOrientation()` method does not cause an
		`orientationChanging` event to be dispatched.

		_OpenFL target support:_ May be called when targeting Adobe AIR only.
		Calls to this method are always ignored on all other targets. Orientation
		may be restricted at build-time only in a project.xml file using
		`<app orientation="landscape"/>` or `<app orientation="portrait"/>`.

		_Adobe AIR profile support:_ This feature is supported on mobile
		devices, but it is not supported on desktop operating systems or AIR for
		TV devices. You can test for support at run time using the
		`Stage.supportsOrientationChange` property. See
		[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
		for more information regarding API support across multiple profiles.

		@see `Stage.supportedOrientations`
		@see `Stage.orientation`
	**/
	public function setOrientation(newOrientation:StageOrientation):Void
	{
		// OpenFL ignores orientation requests on non-mobile targets.
	}

	@:noCompletion private function __broadcastEvent(event:Event):Void
	{
		var dispatchers = DisplayObject.__broadcastEvents.get(event.type);
		if (dispatchers == null) return;
		for (dispatcher in dispatchers)
		{
			if (dispatcher.stage == this || dispatcher.stage == null) dispatcher.__dispatch(event);
		}
	}

	@:noCompletion private function __renderAfterEvent():Void
	{
		__renderDirty = true;
		#if (openfl_flight_web || openfl_flight_native_host)
		if (window != null) @:privateAccess window.__drawStage(this);
		#end
	}

	@:noCompletion private function __syncWindowFullscreen():Void
	{
		var fullscreen = window != null && window.fullscreen;
		if (fullscreen)
		{
			if (__displayState == StageDisplayState.NORMAL) __displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE;
		}
		else
		{
			__displayState = StageDisplayState.NORMAL;
		}
		__resize();
		__dispatchEvent(new FullScreenEvent(FullScreenEvent.FULL_SCREEN, false, false, fullscreen, true));
	}

	#if !(!lime_flight && lime)
	@:noCompletion private function __onFlightWindowFullscreen():Void
	{
		__syncWindowFullscreen();
	}
	#end

	@:noCompletion private function __windowFocusIn():Void
	{
		__broadcastEvent(new Event(Event.ACTIVATE));
		#if !desktop
		focus = __cacheFocus;
		#end
	}

	@:noCompletion private function __windowFocusOut():Void
	{
		#if (openfl_flight_web || openfl_flight_native_host)
		__cancelDirectTouches();
		__cancelMouseTouch();
		#end
		__broadcastEvent(new Event(Event.DEACTIVATE));
		var currentFocus = focus;
		focus = null;
		__cacheFocus = currentFocus;
		__setMouseModifiers(false, false, false, false);
	}

	#if (openfl_flight_web || openfl_flight_native_host)
	private function __windowClosed():Void
	{
		window = null;
		__cancelDirectTouches();
		__cancelMouseTouch();
		__broadcastEvent(new Event(Event.DEACTIVATE));
	}
	#end

	@:noCompletion private function __advanceFrame():Void
	{
		#if ((cpp || neko) && hxtelemetry && !macro)
		Telemetry.__advanceFrame();
		#end
		__broadcastEvent(new Event(Event.ENTER_FRAME));
		__broadcastEvent(new Event(Event.FRAME_CONSTRUCTED));
		__broadcastEvent(new Event(Event.EXIT_FRAME));
		__enterFrame(__deltaTime);
		__deltaTime = 0;
	}

	#if openfl_flight_native_host
	private var __showCairoFrameDirtiness:Bool = false;
	#end

	@:noCompletion private function __renderBeforeDraw(preserveForCairo:Bool = false):Bool
	{
		final dirty = __prepareRender(preserveForCairo);
		if (dirty) __update(false, true);
		return dirty;
	}

	private function __prepareRender(preserveForCairo:Bool):Bool
	{
		if (!__renderDirty) return false;
		__clearRenderDirty(preserveForCairo);
		if (__invalidated)
		{
			__invalidated = false;
			__broadcastEvent(new Event(Event.RENDER));
		}
		return true;
	}

	#if ((cpp || neko) && hxtelemetry && !macro)
	private function __renderWithTelemetry(draw:Bool->Void, preserveForCairo:Bool = false):Void
	{
		final needsUpdate = __prepareRender(preserveForCairo);
		final stack = Telemetry.__unwindStack();
		Telemetry.__startTiming(TelemetryCommandName.RENDER);
		var renderError:haxe.Exception = null;
		try
		{
			if (needsUpdate) __update(false, true);
			draw(needsUpdate);
		}
		catch (error:haxe.Exception)
		{
			renderError = error;
		}
		Telemetry.__endTiming(TelemetryCommandName.RENDER);
		Telemetry.__rewindStack(stack);
		if (renderError != null) throw renderError;
	}
	#end

	#if openfl_flight_native_host
	private function __closeDesktopScene():Void
	{
		if (__scene == null) return;
		__scene.close();
		__scene = null;
	}
	#end

	@:noCompletion private function __getFlightBackgroundColor():Float
	{
		var color = __color == null ? 0xFF000000 : __color;
		return (color & 0xFFFFFF) * 256.0 + ((color >>> 24) & 0xFF);
	}

	@:noCompletion private function __startDrag(sprite:Sprite, lockCenter:Bool, bounds:Rectangle):Void
	{
		__dragObject = sprite;
		if (bounds == null)
		{
			__dragBounds = null;
		}
		else
		{
			var right = bounds.right;
			var bottom = bounds.bottom;
			__dragBounds = new Rectangle(Math.min(bounds.x, right), Math.min(bounds.y, bottom), Math.abs(bounds.width), Math.abs(bounds.height));
		}
		if (sprite != null)
		{
			if (lockCenter)
			{
				__dragOffsetX = 0;
				__dragOffsetY = 0;
			}
			else
			{
				var mouse = new Point(__mouseX, __mouseY);
				if (sprite.parent != null) mouse = sprite.parent.globalToLocal(mouse);
				__dragOffsetX = sprite.x - mouse.x;
				__dragOffsetY = sprite.y - mouse.y;
			}
		}
	}

	@:noCompletion private function __stopDrag(sprite:Sprite):Void
	{
		__dragObject = null;
		__dragBounds = null;
	}

	@:noCompletion private function __updateDrag():Void
	{
		if (__dragObject == null) return;
		var mouse = new Point(__mouseX, __mouseY);
		if (__dragObject.parent != null) mouse = __dragObject.parent.globalToLocal(mouse);
		var x = mouse.x + __dragOffsetX;
		var y = mouse.y + __dragOffsetY;
		if (__dragBounds != null)
		{
			x = Math.max(__dragBounds.x, Math.min(__dragBounds.right, x));
			y = Math.max(__dragBounds.y, Math.min(__dragBounds.bottom, y));
		}
		__dragObject.x = x;
		__dragObject.y = y;
		var mouseEnabled = __dragObject.mouseEnabled;
		var mouseChildren = __dragObject.mouseChildren;
		__dragObject.mouseEnabled = false;
		__dragObject.mouseChildren = false;
		var target = __resolveMouseTarget(__mouseX, __mouseY);
		__dragObject.mouseEnabled = mouseEnabled;
		__dragObject.mouseChildren = mouseChildren;
		__dragObject.dropTarget = target == this ? null : target;
	}

	@:noCompletion private function __dispatchStack(event:Event, stack:Array<DisplayObject>):Void
	{
		var length = stack.length;
		if (length == 0)
		{
			event.eventPhase = EventPhase.AT_TARGET;
			var target:DisplayObject = cast event.target;
			target.__dispatch(event);
			__renderAfterInputEvent(event);
			return;
		}

		event.target = stack[length - 1];
		event.eventPhase = EventPhase.CAPTURING_PHASE;
		for (i in 0...length - 1)
		{
			stack[i].__dispatch(event);
			if (event.__isCanceled)
			{
				__renderAfterInputEvent(event);
				return;
			}
		}

		event.eventPhase = EventPhase.AT_TARGET;
		stack[length - 1].__dispatch(event);
		if (event.__isCanceled || !event.bubbles)
		{
			__renderAfterInputEvent(event);
			return;
		}

		event.eventPhase = EventPhase.BUBBLING_PHASE;
		var i = length - 2;
		while (i >= 0)
		{
			stack[i].__dispatch(event);
			if (event.__isCanceled)
			{
				__renderAfterInputEvent(event);
				return;
			}
			i--;
		}
		__renderAfterInputEvent(event);
	}

	@:noCompletion private function __renderAfterInputEvent(event:Event):Void
	{
		if ((event is MouseEvent) && cast(event, MouseEvent).__updateAfterEventFlag)
		{
			__renderAfterEvent();
		}
		else if ((event is KeyboardEvent) && cast(event, KeyboardEvent).__updateAfterEventFlag)
		{
			__renderAfterEvent();
		}
		else if ((event is TouchEvent) && cast(event, TouchEvent).__updateAfterEventFlag)
		{
			__renderAfterEvent();
		}
	}

	@:noCompletion private function __getEventStack(target:DisplayObject):Array<DisplayObject>
	{
		var stack:Array<DisplayObject> = [];
		var current = target;
		while (current != null)
		{
			stack.unshift(current);
			current = current.parent;
		}
		return stack;
	}

	@:noCompletion private function __dispatchKey(type:String, charCode:Int, keyCode:Int, keyLocation:KeyLocation, control:Bool, alt:Bool, shift:Bool,
		command:Bool):KeyboardEvent
	{
		__cancelKeySignal = false;
		var ctrl = __macKeyboard ? (control || command) : control;
		MouseEvent.__altKey = alt;
		MouseEvent.__commandKey = command;
		MouseEvent.__controlKey = control;
		MouseEvent.__ctrlKey = ctrl;
		MouseEvent.__shiftKey = shift;

		var target:InteractiveObject = __focus == null ? this : __focus;
		var stack = __getEventStack(target);
		if (type == KeyboardEvent.KEY_UP && (keyCode == Keyboard.SPACE || keyCode == Keyboard.ENTER) && (__focus is Sprite))
		{
			var sprite:Sprite = cast __focus;
			if (sprite.buttonMode && sprite.focusRect == true)
			{
				var local = sprite.globalToLocal(new Point(__mouseX, __mouseY));
				var clickEvent = new MouseEvent(MouseEvent.CLICK, true, false, local.x, local.y, null, ctrl, alt, shift, __primaryMouseButtonDown, 0,
					command, control, 0);
				clickEvent.stageX = __mouseX;
				clickEvent.stageY = __mouseY;
				__dispatchStack(clickEvent, stack);
			}
		}

		var event = new KeyboardEvent(type, true, true, charCode, keyCode, keyLocation, ctrl, alt, shift, control, command);
		__dispatchStack(event, stack);
		if (!event.isDefaultPrevented())
		{
			if (type == KeyboardEvent.KEY_DOWN && keyCode == Keyboard.TAB)
			{
				__cancelKeySignal = __changeFocusByTab(shift);
			}
			else if (type == KeyboardEvent.KEY_DOWN && focus != null && ctrl && !alt && !shift
				&& #if (openfl_flight_web || openfl_flight_native_host) focus.__allowsStageClipboardShortcuts() #else !(focus is TextField) #end)
			{
				var shortcutType:String = switch (keyCode)
				{
					case Keyboard.C: Event.COPY;
					case Keyboard.X: Event.CUT;
					case Keyboard.V: Event.PASTE;
					case Keyboard.A: Event.SELECT_ALL;
					default: null;
				};
				if (shortcutType != null) focus.dispatchEvent(new Event(shortcutType, true, true));
			}
		}
		return event;
	}

	@:noCompletion private function __changeFocusByTab(shift:Bool):Bool
	{
		var tabStack:Array<InteractiveObject> = [];
		__tabTest(tabStack);
		var nextIndex = -1;
		var nextObject:InteractiveObject = null;
		var nextOffset = shift ? -1 : 1;
		if (tabStack.length > 1)
		{
			ArraySort.sort(tabStack, function(a:InteractiveObject, b:InteractiveObject):Int return a.tabIndex - b.tabIndex);
			if (tabStack[tabStack.length - 1].tabIndex != -1)
			{
				var i = 0;
				while (i < tabStack.length && tabStack[i].tabIndex == -1) i++;
				if (i > 0) tabStack.splice(0, i);
			}
			if (focus != null)
			{
				var current:DisplayObject = focus;
				var index = tabStack.indexOf(focus);
				while (index == -1 && current != null)
				{
					var currentParent = current.parent;
					if (currentParent != null && currentParent.tabChildren)
					{
						var currentIndex = currentParent.getChildIndex(current);
						if (currentIndex == -1)
						{
							current = currentParent;
							continue;
						}
						var i = currentIndex + nextOffset;
						while (shift ? i >= 0 : i < currentParent.numChildren)
						{
							var sibling = currentParent.getChildAt(i);
							if ((sibling is InteractiveObject))
							{
								index = tabStack.indexOf(cast sibling);
								if (index != -1)
								{
									nextOffset = 0;
									break;
								}
							}
							i += nextOffset;
						}
					}
					else if (shift)
					{
						index = tabStack.indexOf(currentParent);
						if (index != -1) nextOffset = 0;
					}
					current = currentParent;
				}
				nextIndex = index < 0 ? 0 : index + nextOffset;
			}
			else nextIndex = __currentTabOrderIndex;
		}
		else if (tabStack.length == 1)
		{
			nextObject = tabStack[0];
			if (focus == nextObject) nextObject = null;
		}

		var cancelTab = nextIndex >= 0 && nextIndex < tabStack.length;
		if (tabStack.length == 1 || (tabStack.length == 0 && focus != null)) nextIndex = 0;
		else if (tabStack.length > 1)
		{
			if (nextIndex < 0) nextIndex += tabStack.length;
			nextIndex %= tabStack.length;
			nextObject = tabStack[nextIndex];
			if (nextObject == focus)
			{
				nextIndex += nextOffset;
				if (nextIndex < 0) nextIndex += tabStack.length;
				nextIndex %= tabStack.length;
				nextObject = tabStack[nextIndex];
			}
		}

		var focusEvent:FocusEvent = null;
		if (focus != null)
		{
			focusEvent = new FocusEvent(FocusEvent.KEY_FOCUS_CHANGE, true, true, nextObject, shift, 0);
			__dispatchStack(focusEvent, __getEventStack(focus));
			if (focusEvent.isDefaultPrevented()) return true;
		}
		__currentTabOrderIndex = nextIndex;
		if (nextObject != null) focus = nextObject;
		return cancelTab;
	}

	@:noCompletion private static function __mouseHit(object:DisplayObject, stageX:Float, stageY:Float, asHitArea:Bool = false,
		shapeFlag:Bool = true):StagePointerHit
	{
		final container = Std.downcast(object, DisplayObjectContainer);
		final interactive = Std.downcast(object, InteractiveObject);
		final sprite = Std.downcast(object, Sprite);
		final enabled = interactive != null && interactive.mouseEnabled;
		if ((!asHitArea && !object.visible) || object.__isMask
			|| (!asHitArea && interactive != null && !enabled && (container == null || !container.mouseChildren)))
		{
			return {hit: false, target: null};
		}

		if (object.__isPointInScrollRect(stageX, stageY) && (object.mask == null || object.mask.__hitTestMask(stageX, stageY)))
		{
			if (container == null)
			{
				final button = Std.downcast(object, SimpleButton);
				final hit = button == null ? object.__hitTest(stageX, stageY, shapeFlag) : button.__hitTestInteractive(stageX, stageY, shapeFlag);
				return {hit: hit, target: hit && enabled ? interactive : null};
			}

			var descendantHit = false;
			var i = container.__children.length;
			while (--i >= 0)
			{
				var result = __mouseHit(container.__children[i], stageX, stageY, false, shapeFlag);
				if (result.hit)
				{
					descendantHit = true;
					if (!container.mouseChildren) break;
					if (result.target != null) return result;
				}
			}
			if (descendantHit || ((sprite == null || sprite.hitArea == null) && object.__graphics != null
				&& object.__graphics.__hitTest(stageX, stageY, shapeFlag)))
				return {hit: true, target: enabled ? interactive : null};
		}

		// A designated hit area supplies geometry even when its own display object is hidden.
		final area = sprite == null ? null : sprite.hitArea;
		if (!asHitArea && area != null && area != sprite && !area.mouseEnabled && __mouseHit(area, stageX, stageY, true, shapeFlag).hit)
			return {hit: true, target: enabled ? interactive : null};
		return {hit: false, target: null};
	}

	@:noCompletion private function __resolveMouseTarget(stageX:Float, stageY:Float):InteractiveObject
	{
		var i = __children.length;
		while (--i >= 0)
		{
			var result = __mouseHit(__children[i], stageX, stageY);
			if (result.hit && result.target != null) return result.target;
		}
		return this;
	}

	@:noCompletion private function __createMouseEvent(type:String, target:InteractiveObject, localTarget:InteractiveObject, bubbles:Bool, cancelable:Bool,
		button:Int, clickCount:Int, delta:Int = 0):MouseEvent
	{
		var local = localTarget.globalToLocal(new Point(__mouseX, __mouseY));
		var event = new MouseEvent(type, bubbles, cancelable, local.x, local.y, null, MouseEvent.__ctrlKey, MouseEvent.__altKey, MouseEvent.__shiftKey,
			MouseEvent.__buttonDown, delta, MouseEvent.__commandKey, MouseEvent.__controlKey, clickCount);
		event.stageX = __mouseX;
		event.stageY = __mouseY;
		event.target = target;
		return event;
	}

	@:noCompletion private function __dispatchMouseTarget(target:DisplayObject, event:MouseEvent):Void
	{
		event.eventPhase = EventPhase.AT_TARGET;
		event.target = target;
		target.__dispatch(event);
		__renderAfterInputEvent(event);
	}

	@:noCompletion private function __onMouse(type:String, x:Float, y:Float, button:Int, fromTouch:Bool = false):MouseEvent
	{
		if (button > 2) return null;
		__untransformedMouseX = x;
		__untransformedMouseY = y;
		var inverse = __displayMatrix.clone();
		inverse.invert();
		var stagePoint = inverse.transformPoint(new Point(x, y));
		__mouseX = stagePoint.x;
		__mouseY = stagePoint.y;
		var target = __resolveMouseTarget(__mouseX, __mouseY);
		var stack = __getEventStack(target);
		var clickType:String = null;
		var supportsClickCount = false;

		if (type != null)
		{
			switch (type)
			{
				case MouseEvent.MOUSE_DOWN:
					if (focus != target)
					{
						var allowChange = true;
						if (focus != null)
						{
							var focusEvent = new FocusEvent(FocusEvent.MOUSE_FOCUS_CHANGE, true, true, target, false, 0);
							focus.dispatchEvent(focusEvent);
							allowChange = !focusEvent.isDefaultPrevented();
						}
						if (allowChange) focus = target.__allowMouseFocus() ? target : null;
					}
					__mouseDownLeft = target;
					if (__lastClickTarget != target) __lastClickTarget = null;
					__primaryMouseButtonDown = true;
					MouseEvent.__buttonDown = true;
					supportsClickCount = true;
				case MouseEvent.MIDDLE_MOUSE_DOWN:
					__mouseDownMiddle = target;
					supportsClickCount = true;
				case MouseEvent.RIGHT_MOUSE_DOWN:
					__mouseDownRight = target;
					supportsClickCount = true;
				case MouseEvent.MOUSE_UP:
					__primaryMouseButtonDown = false;
					MouseEvent.__buttonDown = false;
					if (__mouseDownLeft != null)
					{
						if (__mouseDownLeft == target) clickType = MouseEvent.CLICK;
						else
						{
							var menuRelease = __tracksMenuRelease(target);
							__mouseDownLeft.dispatchEvent(__createMouseEvent(MouseEvent.RELEASE_OUTSIDE, this, this, true, false, button, 0));
							if (menuRelease) clickType = MouseEvent.CLICK;
						}
						__mouseDownLeft = null;
					}
					supportsClickCount = true;
				case MouseEvent.MIDDLE_MOUSE_UP:
					if (__mouseDownMiddle == target) clickType = MouseEvent.MIDDLE_CLICK;
					__mouseDownMiddle = null;
					supportsClickCount = true;
				case MouseEvent.RIGHT_MOUSE_UP:
					if (__mouseDownRight == target) clickType = MouseEvent.RIGHT_CLICK;
					__mouseDownRight = null;
					supportsClickCount = true;
				default:
			}
		}

		var rawEvent:MouseEvent = null;
		if (type != null)
		{
			#if (openfl_flight_web || openfl_flight_native_host)
			if (!fromTouch) __dispatchMouseTouch(type, target, stack, stagePoint);
			#end
			rawEvent = __createMouseEvent(type, target, target, true, false, button, supportsClickCount ? __mouseClickCount : 0);
			__dispatchStack(rawEvent, stack);
		}
		if (clickType != null)
		{
			var clickEvent = __createMouseEvent(clickType, target, target, true, false, button, 0);
			__dispatchStack(clickEvent, stack);
			if (clickType == MouseEvent.CLICK)
			{
				if (target.doubleClickEnabled)
				{
					var now = openfl.Lib.getTimer();
					if (target == __lastClickTarget && now - __lastClickTime < 500)
					{
						__lastClickTarget = null;
						__dispatchStack(__createMouseEvent(MouseEvent.DOUBLE_CLICK, target, target, true, false, button, 0), stack);
					}
					else
					{
						__lastClickTarget = target;
						__lastClickTime = now;
					}
				}
				else __lastClickTarget = null;
			}
		}

		__refreshMouseCursor(stack);

		if (target != __mouseOverTarget && __mouseOverTarget != null)
		{
			__dispatchStack(__createMouseEvent(MouseEvent.MOUSE_OUT, __mouseOverTarget, __mouseOverTarget, true, false, button, 0), __mouseOutStack);
		}
		var i = 0;
		while (i < __rollOutStack.length)
		{
			var item = __rollOutStack[i];
			if (stack.indexOf(item) == -1)
			{
				__rollOutStack.remove(item);
				if (item.hasEventListener(MouseEvent.ROLL_OUT))
				{
					__dispatchMouseTarget(item, __createMouseEvent(MouseEvent.ROLL_OUT, cast item, __mouseOverTarget, false, false, button, 0));
				}
			}
			else i++;
		}

		var newMouseOverTarget:InteractiveObject = null;
		if (target != __mouseOverTarget)
		{
			newMouseOverTarget = target;
			__mouseOverTarget = target;
			__mouseOutStack = stack;
		}
		for (item in stack)
		{
			if (__rollOutStack.indexOf(item) == -1 && __mouseOverTarget != null)
			{
				if (item.hasEventListener(MouseEvent.ROLL_OVER))
				{
					__dispatchMouseTarget(item, __createMouseEvent(MouseEvent.ROLL_OVER, cast item, __mouseOverTarget, false, false, button, 0));
				}
				__rollOutStack.push(item);
			}
		}
		if (newMouseOverTarget != null)
		{
			__dispatchStack(__createMouseEvent(MouseEvent.MOUSE_OVER, newMouseOverTarget, newMouseOverTarget, true, false, button, 0), stack);
		}
		__updateDrag();
		return rawEvent;
	}

	#if (openfl_flight_web || openfl_flight_native_host)
	private function __dispatchMouseTouch(mouseType:String, target:InteractiveObject, stack:Array<DisplayObject>, point:Point):Void
	{
		final type = switch (mouseType)
		{
			case MouseEvent.MOUSE_DOWN if (Multitouch.inputMode == MultitouchInputMode.TOUCH_POINT && __mouseTouch == null):
				__mouseTouch = new StageTouchContact(0, true, target);
				TouchEvent.TOUCH_BEGIN;
			case MouseEvent.MOUSE_MOVE if (__mouseTouch != null): TouchEvent.TOUCH_MOVE;
			case MouseEvent.MOUSE_UP if (__mouseTouch != null): TouchEvent.TOUCH_END;
			default: return;
		};
		final contact = __mouseTouch;
		if (type == TouchEvent.TOUCH_END) __mouseTouch = null;
		__dispatchContact(type, contact, target, stack, point);
	}

	private function __dispatchContact(type:String, contact:StageTouchContact, target:InteractiveObject, stack:Array<DisplayObject>, point:Point):Void
	{
		final previousStack = contact.stack;
		final previousTarget:InteractiveObject = previousStack == null ? null : cast previousStack[previousStack.length - 1];
		contact.stack = stack;
		contact.point = point;

		__dispatchStack(__createTouchEvent(type, contact, target, point, true), stack);
		if (type == TouchEvent.TOUCH_END && contact.downTarget == target)
			__dispatchStack(__createTouchEvent(TouchEvent.TOUCH_TAP, contact, target, point, true), stack);
		if (previousTarget == target) return;
		if (previousStack != null)
		{
			__dispatchTouchTarget(previousTarget, __createTouchEvent(TouchEvent.TOUCH_OUT, contact, previousTarget, point, true));
			for (item in previousStack)
			{
				if (stack.indexOf(item) == -1 && item.hasEventListener(TouchEvent.TOUCH_ROLL_OUT))
					__dispatchTouchTarget(item, __createTouchEvent(TouchEvent.TOUCH_ROLL_OUT, contact, previousTarget, point, false));
			}
		}
		for (item in stack)
		{
			if ((previousStack == null || previousStack.indexOf(item) == -1) && item.hasEventListener(TouchEvent.TOUCH_ROLL_OVER))
				__dispatchTouchTarget(item, __createTouchEvent(TouchEvent.TOUCH_ROLL_OVER, contact, target, point, false));
		}
		__dispatchTouchTarget(target, __createTouchEvent(TouchEvent.TOUCH_OVER, contact, target, point, true));
	}

	private function __createTouchEvent(type:String, contact:StageTouchContact, localTarget:InteractiveObject, point:Point, bubbles:Bool):TouchEvent
	{
		final local = localTarget.globalToLocal(point);
		final event = new TouchEvent(type, bubbles, false, contact.id, contact.primary, local.x, local.y, contact.width, contact.height, contact.pressure,
			null, MouseEvent.__ctrlKey, MouseEvent.__altKey, MouseEvent.__shiftKey, MouseEvent.__commandKey, MouseEvent.__controlKey);
		event.stageX = point.x;
		event.stageY = point.y;
		return event;
	}

	private function __dispatchTouchTarget(target:DisplayObject, event:TouchEvent):Void
	{
		event.eventPhase = EventPhase.AT_TARGET;
		event.target = target;
		target.__dispatch(event);
		__renderAfterInputEvent(event);
	}

	private function __cancelMouseTouch():Void
	{
		final contact = __mouseTouch;
		__mouseTouch = null;
		if (contact != null) __cancelContact(contact);
	}

	private function __cancelContact(contact:StageTouchContact):Void
	{
		final stack = contact.stack;
		final target:InteractiveObject = cast stack[stack.length - 1];
		__dispatchStack(__createTouchEvent(TouchEvent.TOUCH_END, contact, target, contact.point, true), stack);
	}

	private function __onDirectTouch(id:Int, primary:Bool, width:Float, height:Float, pressure:Float, x:Float, y:Float, action:Int):Void
	{
		var contact = __directTouches.get(id);
		if (action == 1)
		{
			if (contact != null) return;
			#if openfl_flight_web
			if (Multitouch.inputMode != MultitouchInputMode.TOUCH_POINT) return;
			#else
			// Native OpenFL assigns the first new contact as primary, regardless of the host's ID.
			if (__primaryDirectTouch == null) __primaryDirectTouch = id;
			primary = __primaryDirectTouch == id;
			#end
		}
		else if (contact == null) return;
		if (action >= 2)
		{
			__directTouches.remove(id);
			#if openfl_flight_native_host
			if (__primaryDirectTouch == id) __primaryDirectTouch = null;
			#end
		}
		if (action == 3)
		{
			__cancelContact(contact);
			return;
		}

		final point = new Point(x, y);
		@:privateAccess __displayMatrix.__transformInversePoint(point);
		final target = __resolveMouseTarget(point.x, point.y);
		if (contact == null)
		{
			contact = new StageTouchContact(id, primary, target);
			__directTouches.set(id, contact);
		}
		contact.width = width;
		contact.height = height;
		contact.pressure = pressure;
		final type = switch (action)
		{
			case 0: TouchEvent.TOUCH_MOVE;
			case 1: TouchEvent.TOUCH_BEGIN;
			default: TouchEvent.TOUCH_END;
		};
		__dispatchContact(type, contact, target, __getEventStack(target), point);
	}

	private function __cancelDirectTouches():Void
	{
		final contacts = [for (contact in __directTouches) contact];
		__directTouches.clear();
		#if openfl_flight_native_host
		__primaryDirectTouch = null;
		#end
		for (contact in contacts) __cancelContact(contact);
	}
	#end

	private function __tracksMenuRelease(target:InteractiveObject):Bool
	{
		var pressed = Std.downcast(__mouseDownLeft, SimpleButton);
		if (pressed == null || !pressed.enabled || !pressed.trackAsMenu || pressed == target) return false;
		var hovered = Std.downcast(target, SimpleButton);
		return hovered == null ? (target is MovieClip) : hovered.enabled;
	}

	private function __refreshMouseCursor(?stack:Array<DisplayObject>):Void
	{
		#if ((!lime_flight && lime) || openfl_flight_web || openfl_flight_native_host)
		if (window == null) return;
		if (Mouse.__hidden || Mouse.__cursor != MouseCursor.AUTO)
		{
			#if (openfl_flight_web || openfl_flight_native_host)
			@:privateAccess window.__setSystemCursor(Mouse.__hidden ? null : Mouse.__cursor);
			#end
			return;
		}
		var cursor:MouseCursor = null;
		if (__mouseDownLeft != null)
		{
			cursor = __mouseDownLeft.__getCursor();
		}
		else
		{
			for (item in (stack == null ? __mouseOutStack : stack))
			{
				cursor = item.__getCursor();
				if (cursor != null) break;
			}
		}
		#if ((!lime_flight && lime) && !openfl_flight_native_host)
		window.cursor = cursor == null ? MouseCursor.ARROW : cursor;
		#else
		@:privateAccess window.__setSystemCursor(cursor == null ? MouseCursor.ARROW : cursor);
		#end
		#end
	}

	@:noCompletion private function __dispatchPendingMouseEvent():Void
	{
		if (__pendingMouseEvent)
		{
			__pendingMouseEvent = false;
			__onMouse(MouseEvent.MOUSE_MOVE, __pendingMouseX, __pendingMouseY, 0, __pendingMouseFromTouch);
		}
		else if (__mouseOverTarget != null)
		{
			__onMouse(null, __untransformedMouseX, __untransformedMouseY, 0);
		}
	}

	@:noCompletion private function __queueMouseMove(x:Float, y:Float, fromTouch:Bool = false):Void
	{
		#if openfl_always_dispatch_mouse_events
		__onMouse(MouseEvent.MOUSE_MOVE, x, y, 0, fromTouch);
		#else
		__pendingMouseEvent = true;
		__pendingMouseX = x;
		__pendingMouseY = y;
		__pendingMouseFromTouch = fromTouch;
		#end
	}

	@:noCompletion private function __setMouseModifiers(control:Bool, alt:Bool, shift:Bool, command:Bool):Void
	{
		MouseEvent.__controlKey = control;
		MouseEvent.__ctrlKey = __macKeyboard ? control || command : control;
		MouseEvent.__altKey = alt;
		MouseEvent.__shiftKey = shift;
		MouseEvent.__commandKey = command;
	}

	@:noCompletion private function __onMouseButton(x:Float, y:Float, button:Int, pressed:Bool, clickCount:Int, fromTouch:Bool = false):Void
	{
		var type = switch (button)
		{
			case 1: pressed ? MouseEvent.MIDDLE_MOUSE_DOWN : MouseEvent.MIDDLE_MOUSE_UP;
			case 2: pressed ? MouseEvent.RIGHT_MOUSE_DOWN : MouseEvent.RIGHT_MOUSE_UP;
			default: pressed ? MouseEvent.MOUSE_DOWN : MouseEvent.MOUSE_UP;
		};
		__mouseClickCount = clickCount;
		__onMouse(type, x, y, button, fromTouch);
	}

	@:noCompletion private function __onMouseWheel(deltaY:Float):MouseEvent
	{
		var target = __resolveMouseTarget(__mouseX, __mouseY);
		var event = __createMouseEvent(MouseEvent.MOUSE_WHEEL, target, target, true, true, 0, 0, Std.int(deltaY));
		__dispatchStack(event, __getEventStack(target));
		return event;
	}

	@:noCompletion private function __onWindowLeave():Void
	{
		if (MouseEvent.__buttonDown) return;
		__dispatchPendingMouseEvent();
		__dispatchEvent(new Event(Event.MOUSE_LEAVE));
	}

	#if (openfl_flight_web || openfl_flight_native_host)
	private function __cancelPointer():Void
	{
		__cancelMouseTouch();
		__mouseDownLeft = null;
		__mouseDownMiddle = null;
		__mouseDownRight = null;
		__lastClickTarget = null;
		__primaryMouseButtonDown = false;
		MouseEvent.__buttonDown = false;
		__onWindowLeave();
	}
	#end

	#if !flash
	// The stage is a Lime module, as in stock OpenFL: its window's application updates reach it through the module,
	// and the window adds it when it opens and removes it when it closes.
	@:noCompletion private function __registerLimeModule(application:lime.app.Application):Void
	{
		#if (openfl_flight_web || openfl_flight_native_host)
		if (window != null) application.onUpdate.add(@:privateAccess window.__onApplicationUpdate);
		#end
	}

	@:noCompletion private function __unregisterLimeModule(application:lime.app.Application):Void
	{
		#if (openfl_flight_web || openfl_flight_native_host)
		if (window != null) application.onUpdate.remove(@:privateAccess window.__onApplicationUpdate);
		#end
	}
	#end

	#if ((!lime_flight && lime) && !openfl_flight_native_host)
	@:noCompletion private function __registerLegacyLimeModule(application:Application):Void
	{
		this.application = application;
		application.onUpdate.add(__onLimeUpdate);
		if (window != null)
		{
			window.onClose.add(__onLimeWindowClose);
			window.onFocusIn.add(__onLimeWindowFocusIn);
			window.onFocusOut.add(__onLimeWindowFocusOut);
			window.onFullscreen.add(__onLimeWindowFullscreen);
			window.onKeyDown.add(__onLimeKeyDown);
			window.onKeyUp.add(__onLimeKeyUp);
			window.onLeave.add(__onLimeWindowLeave);
			window.onMouseDown.add(__onLimeMouseDown);
			window.onMouseMove.add(__onLimeMouseMove);
			window.onMouseMoveRelative.add(__onLimeMouseMoveRelative);
			window.onMouseUp.add(__onLimeMouseUp);
			window.onMouseWheel.add(__onLimeMouseWheel);
			window.onResize.add(__onLimeWindowResize);
		}
	}

	@:noCompletion private function __unregisterLegacyLimeModule(application:Application):Void
	{
		application.onUpdate.remove(__onLimeUpdate);
		if (window != null)
		{
			window.onClose.remove(__onLimeWindowClose);
			window.onFocusIn.remove(__onLimeWindowFocusIn);
			window.onFocusOut.remove(__onLimeWindowFocusOut);
			window.onFullscreen.remove(__onLimeWindowFullscreen);
			window.onKeyDown.remove(__onLimeKeyDown);
			window.onKeyUp.remove(__onLimeKeyUp);
			window.onLeave.remove(__onLimeWindowLeave);
			window.onMouseDown.remove(__onLimeMouseDown);
			window.onMouseMove.remove(__onLimeMouseMove);
			window.onMouseMoveRelative.remove(__onLimeMouseMoveRelative);
			window.onMouseUp.remove(__onLimeMouseUp);
			window.onMouseWheel.remove(__onLimeMouseWheel);
			window.onResize.remove(__onLimeWindowResize);
		}
	}

	@:noCompletion private function __onLimeUpdate(deltaTime:Int):Void
	{
		__deltaTime = deltaTime;
		__dispatchPendingMouseEvent();
	}

	@:noCompletion private function __onLimeWindowClose():Void
	{
		__broadcastEvent(new Event(Event.DEACTIVATE));
	}

	@:noCompletion private function __onLimeWindowFocusIn():Void
	{
		__windowFocusIn();
	}

	@:noCompletion private function __onLimeWindowFocusOut():Void
	{
		__windowFocusOut();
	}

	@:noCompletion private function __onLimeWindowFullscreen():Void
	{
		__syncWindowFullscreen();
	}

	@:noCompletion private function __dispatchKeyboardEvent(type:String, key:KeyCode, modifier:KeyModifier):KeyboardEvent
	{
		var keyCode = Keyboard.__convertKeyCode(key);
		return __dispatchKey(type, Keyboard.__getCharCode(keyCode, modifier.shiftKey, modifier.capsLock), keyCode, Keyboard.__getKeyLocation(key),
			modifier.ctrlKey, modifier.altKey, modifier.shiftKey, modifier.metaKey);
	}

	@:noCompletion private function __onLimeKeyDown(key:KeyCode, modifier:KeyModifier):Void
	{
		if (__dispatchKeyboardEvent(KeyboardEvent.KEY_DOWN, key, modifier).isDefaultPrevented() || __cancelKeySignal) window.onKeyDown.cancel();
	}

	@:noCompletion private function __onLimeKeyUp(key:KeyCode, modifier:KeyModifier):Void
	{
		if (__dispatchKeyboardEvent(KeyboardEvent.KEY_UP, key, modifier).isDefaultPrevented() || __cancelKeySignal) window.onKeyUp.cancel();
	}

	@:noCompletion private function __onLimeMouseDown(x:Float, y:Float, button:Int):Void
	{
		__dispatchPendingMouseEvent();
		__onMouseButton(Std.int(x * window.scale), Std.int(y * window.scale), button, true, window.clickCount);
		if (!showDefaultContextMenu && button == 2) window.onMouseDown.cancel();
	}

	@:noCompletion private function __onLimeMouseMove(x:Float, y:Float):Void
	{
		__queueMouseMove(Std.int(x * window.scale), Std.int(y * window.scale));
	}

	@:noCompletion private function __onLimeMouseMoveRelative(x:Float, y:Float):Void {}

	@:noCompletion private function __onLimeMouseUp(x:Float, y:Float, button:Int):Void
	{
		__dispatchPendingMouseEvent();
		__onMouseButton(Std.int(x * window.scale), Std.int(y * window.scale), button, false, window.clickCount);
		if (!showDefaultContextMenu && button == 2) window.onMouseUp.cancel();
	}

	@:noCompletion private function __onLimeMouseWheel(deltaX:Float, deltaY:Float, deltaMode:MouseWheelMode):Void
	{
		__dispatchPendingMouseEvent();
		var delta = deltaMode == MouseWheelMode.PIXELS ? deltaY * window.scale : deltaY;
		if (__onMouseWheel(delta).isDefaultPrevented()) window.onMouseWheel.cancel();
	}

	@:noCompletion private function __onLimeWindowLeave():Void
	{
		__onWindowLeave();
	}

	@:noCompletion private function __onLimeWindowResize(width:Int, height:Int):Void
	{
		__resize();
	}
	#end

	@:noCompletion private static function get_supportsOrientationChange():Bool return false;
	@:noCompletion private function get_autoOrients():Bool return __autoOrients;
	@:noCompletion private function set_autoOrients(value:Bool):Bool return false;
	@:noCompletion private function get_color():Null<Int> return __color;

	@:noCompletion private function set_color(value:Null<Int>):Null<Int>
	{
		var normalized = value == null ? 0xFF000000 : ((0xFF << 24) | (value & 0xFFFFFF));
		#if openfl_flight_native_host
		if (__color != normalized) __setRenderDirty();
		#end
		__color = normalized;
		#if !openfl_flight_native_host
		if (__scene != null) __scene.color = normalized;
		#end
		return value;
	}

	@:keep @:noCompletion private function get_browserZoomFactor():Float return __browserZoomFactor;

	@:noCompletion private function get_contentsScaleFactor():Float
	{
		#if openfl_flight_web
		if (__browserZoomAffectsBackingScale) return __contentsScaleFactor / __browserZoomFactor;
		#end
		return __contentsScaleFactor;
	}

	#if openfl_flight_web
	@:noCompletion private function __onBrowserZoom(factor:Float, changesBackingScale:Bool):Void
	{
		__browserZoomFactor = factor;
		__browserZoomAffectsBackingScale = changesBackingScale;
		__resize();
		for (layer in stage3Ds) @:privateAccess layer.context3D?.__onBrowserZoom();
		if (window != null && window.stage == this) dispatchEvent(new Event(Event.BROWSER_ZOOM_CHANGE));
	}
	#end
	@:noCompletion private function get_deviceOrientation():StageOrientation return __orientation;
	@:noCompletion private function get_displayState():StageDisplayState return __displayState;

	@:noCompletion private function set_displayState(value:StageDisplayState):StageDisplayState
	{
		__displayState = value;
		if (window != null) window.fullscreen = value != StageDisplayState.NORMAL;
		return value;
	}

	@:noCompletion private function get_focus():InteractiveObject return __focus;

	@:noCompletion private function set_focus(value:InteractiveObject):InteractiveObject
	{
		if (__focus == value && (value != null || __cacheFocus == null)) return value;
		var oldFocus = __focus;
		__focus = value;
		__cacheFocus = value;
		#if openfl_flight_desktop_keyboard
		if (oldFocus != null) oldFocus.__setDesktopInputFocus(false);
		if (value != null) value.__setDesktopInputFocus(true);
		#end
		if (oldFocus != null)
		{
			__dispatchStack(new FocusEvent(FocusEvent.FOCUS_OUT, true, false, value), __getEventStack(oldFocus));
		}
		if (value != null)
		{
			__dispatchStack(new FocusEvent(FocusEvent.FOCUS_IN, true, false, oldFocus), __getEventStack(value));
		}
		return value;
	}

	@:noCompletion private function get_frameRate():Float return __frameRate;
	@:noCompletion private function set_frameRate(value:Float):Float
	{
		__frameRate = value;
		if (window != null) window.frameRate = value;
		return value;
	}
	@:noCompletion private function get_fullScreenHeight():UInt return stageHeight;
	@:noCompletion private function get_fullScreenSourceRect():Rectangle return __fullScreenSourceRect == null ? null : __fullScreenSourceRect.clone();

	@:noCompletion private function set_fullScreenSourceRect(value:Rectangle):Rectangle
	{
		__fullScreenSourceRect = value == null ? null : value.clone();
		__resize();
		return value;
	}

	@:noCompletion private function get_fullScreenWidth():UInt return stageWidth;
	@:noCompletion private override function set_height(value:Float):Float return height;
	@:noCompletion private override function get_mouseX():Float return __mouseX;
	@:noCompletion private override function get_mouseY():Float return __mouseY;
	@:noCompletion private function get_orientation():StageOrientation return __orientation;
	@:noCompletion private function get_quality():StageQuality return __quality;
	@:noCompletion private function set_quality(value:StageQuality):StageQuality return __quality = value;
	@:noCompletion private override function set_rotation(value:Float):Float return 0;
	@:noCompletion private function get_scaleMode():StageScaleMode return __scaleMode;

	@:noCompletion private function set_scaleMode(value:StageScaleMode):StageScaleMode
	{
		__scaleMode = value;
		__resize();
		return value;
	}

	@:noCompletion private override function set_scaleX(value:Float):Float return 0;
	@:noCompletion private override function set_scaleY(value:Float):Float return 0;

	@:noCompletion private function get_supportedOrientations():Vector<StageOrientation>
	{
		return new Vector<StageOrientation>();
	}

	@:noCompletion private override function get_tabEnabled():Bool return false;
	@:noCompletion private override function set_tabEnabled(value:Bool):Bool return __throwStageProperty("tabEnabled");
	@:noCompletion private override function get_tabIndex():Int return -1;
	@:noCompletion private override function set_tabIndex(value:Int):Int return __throwStageProperty("tabIndex");
	@:noCompletion private override function set_transform(value:Transform):Transform return transform;
	@:noCompletion private override function set_width(value:Float):Float return width;
	@:noCompletion private override function set_x(value:Float):Float return 0;
	@:noCompletion private override function set_y(value:Float):Float return 0;

	@:noCompletion private function __throwStageProperty<T>(property:String):T
	{
		throw new IllegalOperationError("The " + property + " property cannot be set on the Stage.");
	}

	@:noCompletion private function __applyScaleAndAlign(windowWidth:Float, windowHeight:Float, scaleX:Float, scaleY:Float):Void
	{
		var visibleWidth = __logicalWidth - Math.round((__logicalWidth * scaleX - windowWidth) / scaleX);
		var visibleHeight = __logicalHeight - Math.round((__logicalHeight * scaleY - windowHeight) / scaleY);
		var visibleX = 0.0;
		var visibleY = 0.0;
		switch (align)
		{
			case null:
				visibleX = Math.round((__logicalWidth - visibleWidth) / 2);
				visibleY = Math.round((__logicalHeight - visibleHeight) / 2);
			case StageAlign.BOTTOM_RIGHT:
				visibleX = Math.round(__logicalWidth - visibleWidth);
				visibleY = Math.round(__logicalHeight - visibleHeight);
			case StageAlign.BOTTOM:
				visibleX = Math.round((__logicalWidth - visibleWidth) / 2);
				visibleY = Math.round(__logicalHeight - visibleHeight);
			case StageAlign.BOTTOM_LEFT:
				visibleY = Math.round(__logicalHeight - visibleHeight);
			case StageAlign.RIGHT:
				visibleX = Math.round(__logicalWidth - visibleWidth);
				visibleY = Math.round((__logicalHeight - visibleHeight) / 2);
			case StageAlign.LEFT:
				visibleY = Math.round((__logicalHeight - visibleHeight) / 2);
			case StageAlign.TOP_RIGHT:
				visibleX = Math.round(__logicalWidth - visibleWidth);
			case StageAlign.TOP:
				visibleX = Math.round((__logicalWidth - visibleWidth) / 2);
			default:
		}
		__displayMatrix.translate(-visibleX, -visibleY);
		__displayMatrix.scale(scaleX, scaleY);
	}

	@:noCompletion private function __resize():Void
	{
		if (__displayMatrix == null || __scene == null) return;
		var oldWidth = stageWidth;
		var oldHeight = stageHeight;
		var windowScale = window == null || window.scale <= 0 ? 1.0 : window.scale;
		__contentsScaleFactor = windowScale;
		var windowWidth = window == null ? stageWidth : Std.int(window.width * windowScale);
		var windowHeight = window == null ? stageHeight : Std.int(window.height * windowScale);
		__displayMatrix.identity();
		if (window != null && window.fullscreen && __fullScreenSourceRect != null)
		{
			stageWidth = Std.int(__fullScreenSourceRect.width);
			stageHeight = Std.int(__fullScreenSourceRect.height);
			__displayMatrix.translate(-__fullScreenSourceRect.x, -__fullScreenSourceRect.y);
			if (stageWidth != 0 && stageHeight != 0) __displayMatrix.scale(windowWidth / stageWidth, windowHeight / stageHeight);
		}
		else if (__logicalWidth == 0 || __logicalHeight == 0 || scaleMode == StageScaleMode.NO_SCALE || windowWidth == 0 || windowHeight == 0)
		{
			#if openfl_dpi_aware
			stageWidth = windowWidth;
			stageHeight = windowHeight;
			#else
			stageWidth = Math.round(windowWidth / windowScale);
			stageHeight = Math.round(windowHeight / windowScale);
			__displayMatrix.scale(windowScale, windowScale);
			#end
		}
		else
		{
			stageWidth = __logicalWidth;
			stageHeight = __logicalHeight;
			switch (scaleMode)
			{
				case StageScaleMode.EXACT_FIT:
					__displayMatrix.scale(windowWidth / __logicalWidth, windowHeight / __logicalHeight);
				case StageScaleMode.NO_BORDER:
					var scale = Math.max(windowWidth / __logicalWidth, windowHeight / __logicalHeight);
					__applyScaleAndAlign(windowWidth, windowHeight, scale, scale);
				default:
					var scale = Math.min(windowWidth / __logicalWidth, windowHeight / __logicalHeight);
					__applyScaleAndAlign(windowWidth, windowHeight, scale, scale);
			}
		}
		#if openfl_flight_native_host
		__scene.resize(stageWidth, stageHeight);
		#else
		FlightScene2D.setScene2DSize(__scene, stageWidth, stageHeight);
		#end
		for (stage3D in stage3Ds) stage3D.__resize(windowWidth, windowHeight);
		__setRenderDirty();
		if (oldWidth != stageWidth || oldHeight != stageHeight)
		{
			__setTransformDirty();
			dispatchEvent(new Event(Event.RESIZE));
		}
	}

	@:noCompletion private var __uncaughtErrorEvents:UncaughtErrorEvents;

	private static function __findListenerErrorHandler():(Event, Any)->Void
	{
		var currentStage = openfl.Lib.current.stage;
		return currentStage == null || !currentStage.__uncaughtErrorEvents.__enabled ? null : currentStage.__handleListenerError;
	}

	private function __handleListenerError(event:Event, error:Any):Void
	{
		if (!(event is UncaughtErrorEvent)) __handleError(error);
	}

	@:noCompletion private function __handleError(error:Any):Void
	{
		var event = new UncaughtErrorEvent(UncaughtErrorEvent.UNCAUGHT_ERROR, true, true, error);
		__uncaughtErrorEvents.dispatchEvent(event);
		if (!event.isDefaultPrevented()) throw error;
	}

	@:noCompletion private function __setLogicalSize(width:Int, height:Int):Void
	{
		__logicalWidth = width;
		__logicalHeight = height;
		__resize();
	}
}

private typedef StagePointerHit =
{
	final hit:Bool;
	final target:InteractiveObject;
}

#if (openfl_flight_web || openfl_flight_native_host)
private class StageTouchContact
{
	public final id:Int;
	public final primary:Bool;
	public final downTarget:InteractiveObject;
	public var point:Point;
	public var stack:Array<DisplayObject>;
	public var width = 1.0;
	public var height = 1.0;
	public var pressure = 1.0;

	public function new(id:Int, primary:Bool, downTarget:InteractiveObject)
	{
		this.id = id;
		this.primary = primary;
		this.downTarget = downTarget;
	}
}
#end
#else
typedef Stage = flash.display.Stage;
#end
